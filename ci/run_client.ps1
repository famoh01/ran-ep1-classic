# ============================================================================
#  CLIENT MODE v5: เปิดเกม, ย้ายหน้าต่างมาที่ 0,0, ถ่ายภาพหน้า login เต็มจอ
# ============================================================================
function SqlExec([string]$db, [string]$q) {
    $cs = "Server=.\SQLEXPRESS;Database=$db;User Id=sa;Password=$($env:SA_PW);TrustServerCertificate=True;Encrypt=False"
    $cn = New-Object System.Data.SqlClient.SqlConnection $cs
    $cn.Open(); $cmd = $cn.CreateCommand(); $cmd.CommandText = $q; $cmd.CommandTimeout = 90
    $rd = $cmd.ExecuteReader(); $rows = @()
    while ($rd.Read()) { $v = @(); for ($i = 0; $i -lt $rd.FieldCount; $i++) { $v += [string]$rd.GetValue($i) }; $rows += ($v -join ' | ') }
    $rd.Close(); $cn.Close(); return $rows
}
$ui = @'
using System;
using System.Runtime.InteropServices;
public class Gui {
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
}
'@
$guiOk = $true
try { Add-Type -TypeDefinition $ui -ErrorAction Stop } catch { $guiOk = $false; Log ('    Gui helper ไม่ได้: ' + $_.Exception.Message) }
$sevenZip = 'C:\ProgramData\Chocolatey\bin\7z.exe'
if (-not (Test-Path $sevenZip)) { $sevenZip = (Get-Command 7z -ErrorAction SilentlyContinue).Source }

Hdr 'C1) เปิดเซิร์ฟเวอร์ 4 ตัวจาก game-server.rar'
$origSrv = Join-Path $orig 'game-server'
& (Join-Path $PWD 'toolkit\_เครื่องมือ\patch_cfg.ps1') -ServerDir $origSrv -Ip '127.0.0.1' -Pw $env:SA_PW 2>&1 | ForEach-Object { Log ('    ' + $_) }
& (Join-Path $PWD 'toolkit\_เครื่องมือ\start_original.ps1') -ServerDir $origSrv -Ip '127.0.0.1' -WaitSession 45 -WaitField 240 -WaitAgent 150 -WaitLogin 90 2>&1 | ForEach-Object { Log ('    ' + $_) }
$upOk = $true; foreach ($pt in 6000, 6103, 6104, 6161) { if (-not (Get-NetTCPConnection -State Listen -LocalPort $pt -ErrorAction SilentlyContinue)) { $upOk = $false } }
Check $upOk 'เซิร์ฟเวอร์ 4 ตัวเปิดครบ'

Hdr 'C2) สร้าง account (UserPass varchar(20) -> เก็บรหัสตรง ๆ)'
$acc = 'test01'; $pw2 = 'test1234'
foreach ($q in @("IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'")) { try { SqlExec 'RanUser' $q | Out-Null } catch { } }
$made = $false
foreach ($q in @(
  "INSERT INTO UserInfo (UserName,UserID,UserPass,UserAge,UserType,UserAvailable,CreateDate) VALUES ('$acc','$acc','$pw2',30,0,1,GETDATE())",
  "INSERT INTO UserInfo (UserName,UserPass,UserAge) VALUES ('$acc','$pw2',30)"
)) { try { SqlExec 'RanUser' $q | Out-Null; $made = $true; break } catch { Log ('    ลองไม่ผ่าน: ' + $_.Exception.Message) } }
Check $made 'สร้าง account test01 / test1234'
try { foreach ($r in (SqlExec 'RanUser' "SELECT UserName+' / '+UserPass+' / age='+CAST(ISNULL(UserAge,0) AS varchar) FROM UserInfo")) { Log ('    ในระบบ: ' + $r) } } catch { }

Hdr 'C3) แตก client (ถ้ายังไม่มี) + เปิดเกม'
$clientRar = Join-Path $env:RUNNER_TEMP 'game-client.rar'
$clientDir = Join-Path $env:RUNNER_TEMP 'client'
$clientRoot = Join-Path $clientDir 'game-client'
if (-not (Test-Path -LiteralPath (Join-Path $clientRoot 'MiniA.exe'))) {
    if (-not (Test-Path $clientRar) -or (Get-Item $clientRar).Length -lt 100MB) {
        curl.exe -L --retry 2 --max-time 1500 -o $clientRar 'https://drive.usercontent.google.com/download?id=1pCwg7E8Im0K20wD_1BhdLGekMELNiBR9&export=download&confirm=t' 2>&1 | Select-Object -Last 1 | ForEach-Object { Log ('    ' + $_) }
    }
    New-Item -ItemType Directory -Path $clientDir -Force | Out-Null
    & $sevenZip x -p'S.M.CW.' -o"$clientDir" -y $clientRar 2>&1 | Select-Object -Last 1 | ForEach-Object { Log ('      ' + $_) }
}
Check (Test-Path -LiteralPath (Join-Path $clientRoot 'MiniA.exe')) 'มี client พร้อมใช้' $clientRoot

# ย่อหน้าต่างเซิร์ฟเวอร์ลง taskbar เพื่อให้เห็นเกมเต็มจอ
foreach ($n in 'ServerSession', 'ServerField', 'ServerAgent', 'ServerLogin') {
    $p1 = Get-Process -Name "*$n*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p1 -and $guiOk) { try { [Gui]::ShowWindow($p1.MainWindowHandle, 6) | Out-Null } catch { } }
}

$hs = Join-Path $clientRoot 'HackShield'
if (Test-Path -LiteralPath $hs) {
    try { Rename-Item -LiteralPath $hs -NewName 'HackShield_off' -Force; Info 'ปิด HackShield (rename) เพื่อทดสอบอินพุต' }
    catch { Log ('    เปลี่ยนชื่อ HackShield ไม่ได้: ' + $_.Exception.Message) }
}
$cp = Start-Process -FilePath (Join-Path $clientRoot 'MiniA.exe') -ArgumentList 'app_run' -WorkingDirectory $clientRoot -PassThru
Info "เปิดเกม pid=$($cp.Id)"

$moved = $false
for ($i = 1; $i -le 16; $i++) {
    Start-Sleep -Seconds 6
    try { $cp.Refresh() } catch { Log '    เกมปิดตัวไป'; break }
    $hwnd = $cp.MainWindowHandle
    if ($hwnd -ne [IntPtr]::Zero -and -not $moved -and $guiOk) {
        try {
            [Gui]::ShowWindow($hwnd, 9) | Out-Null
            [Gui]::SetWindowPos($hwnd, [IntPtr]::Zero, 0, 0, 1024, 768, 0x0040) | Out-Null
            [Gui]::SetForegroundWindow($hwnd) | Out-Null
            $moved = $true
            Info "ย้ายหน้าต่างเกมมาที่ (0,0) ขนาด 1024x768 แล้ว"
        } catch { }
    }
    Info ("วินาทีที่ " + ($i * 6) + ": ram=" + [math]::Round($cp.WorkingSet64/1MB) + "MB resp=" + $cp.Responding + " title='" + $cp.MainWindowTitle + "'")
    Shot ("game-" + ($i * 6))
}
Hdr 'C4) ล็อกอิน v7 - ปิด HackShield + ลองพิมพ์/คลิกหลายแบบ'
$src7 = @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class G7 {
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] static extern short VkKeyScan(char c);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  public static void Prep(IntPtr h) {
    ShowWindow(h, 9); SetWindowPos(h, IntPtr.Zero, 0, 0, 1024, 768, 0x0040);
    keybd_event(0x12, 0, 0, IntPtr.Zero); keybd_event(0x12, 0, 2, IntPtr.Zero);
    System.Threading.Thread.Sleep(150); SetForegroundWindow(h); System.Threading.Thread.Sleep(400); }
  public static void Click(int x, int y) {
    SetCursorPos(x, y); System.Threading.Thread.Sleep(300);
    mouse_event(0x0002, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(130);
    mouse_event(0x0004, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(450); }
  public static void Type(string s) {
    foreach (char c in s) { short v = VkKeyScan(c); if (v == -1) continue;
      byte vk = (byte)(v & 0xFF); bool sh = ((v >> 8) & 1) != 0;
      if (sh) keybd_event(0x10, 0, 0, IntPtr.Zero);
      keybd_event(vk, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(80);
      keybd_event(vk, 0, 2, IntPtr.Zero);
      if (sh) keybd_event(0x10, 0, 2, IntPtr.Zero);
      System.Threading.Thread.Sleep(120); } }
  public static void Enter() { keybd_event(0x0D, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(90);
    keybd_event(0x0D, 0, 2, IntPtr.Zero); System.Threading.Thread.Sleep(200); }
}
"@
& {
    try { Add-Type -TypeDefinition $src7 -ErrorAction Stop } catch { Log ('    FAIL: ' + $_.Exception.Message); return }
    $game = Get-Process -Name 'MiniA' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $game) { Log '    ไม่พบเกม'; return }
    $h = $game.MainWindowHandle
    [G7]::Prep($h)
    Info ('โฟกัส fg=' + ([G7]::GetForegroundWindow() -eq $h))
    Start-Sleep -Milliseconds 600; Shot 'v7-00'
    Log '    [1] คลิกช่องชื่อผู้ใช้ (500,292) แล้วพิมพ์ test01'
    [G7]::Click(500, 292)
    [G7]::Type('test01')
    Start-Sleep -Seconds 1; Shot 'v7-01-id'
    Log '    [2] คลิกช่องรหัส (500,485) แล้วพิมพ์ test1234'
    [G7]::Click(500, 485)
    [G7]::Type('test1234')
    Start-Sleep -Seconds 1; Shot 'v7-02-pw'
    Log '    [3] กด Enter'
    [G7]::Enter(); Start-Sleep -Seconds 4; Shot 'v7-03-enter'
    foreach ($k in 1..4) { Start-Sleep -Seconds 8; Shot ('v7-1' + $k) }
    try { $game.Refresh(); Info ('ram=' + [math]::Round($game.WorkingSet64/1MB) + 'MB resp=' + $game.Responding) } catch { }
}
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
