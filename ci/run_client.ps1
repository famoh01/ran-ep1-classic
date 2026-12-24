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
$src10 = @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class GA {
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  [DllImport("user32.dll")] public static extern bool ScreenToClient(IntPtr h, ref POINT p);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  public static string Prep(IntPtr h) {
    ShowWindow(h, 9); SetWindowPos(h, IntPtr.Zero, 0, 0, 1024, 768, 0x0040);
    keybd_event(0x12, 0, 0, IntPtr.Zero); keybd_event(0x12, 0, 2, IntPtr.Zero);
    System.Threading.Thread.Sleep(150); SetForegroundWindow(h); SetFocus(h);
    System.Threading.Thread.Sleep(400); return "prep ok"; }
  public static string WmClick(IntPtr h, int sx, int sy) {
    POINT p; p.X = sx; p.Y = sy; ScreenToClient(h, ref p);
    IntPtr lp = (IntPtr)((p.Y << 16) | (p.X & 0xFFFF));
    PostMessage(h, 0x0200, IntPtr.Zero, lp); System.Threading.Thread.Sleep(120);
    PostMessage(h, 0x0201, (IntPtr)1, lp);  System.Threading.Thread.Sleep(150);
    PostMessage(h, 0x0202, IntPtr.Zero, lp); System.Threading.Thread.Sleep(350);
    return "wmclick client=" + p.X + "," + p.Y; }
  public static void WmKey(IntPtr h, char c) {
    int code = (int)c;
    PostMessage(h, 0x0100, (IntPtr)code, (IntPtr)0x00000001);
    System.Threading.Thread.Sleep(60);
    PostMessage(h, 0x0102, (IntPtr)code, (IntPtr)0x00000001);
    System.Threading.Thread.Sleep(60);
    PostMessage(h, 0x0101, (IntPtr)code, (IntPtr)unchecked((int)0xC0000001));
    System.Threading.Thread.Sleep(120); }
  public static void WmText(IntPtr h, string s) { foreach (char c in s) { WmKey(h, char.ToUpper(c)); } }
  public static void WmEnter(IntPtr h) { PostMessage(h, 0x0100, (IntPtr)0x0D, (IntPtr)1); PostMessage(h, 0x0102, (IntPtr)0x0D, (IntPtr)1); PostMessage(h, 0x0101, (IntPtr)0x0D, (IntPtr)unchecked((int)0xC0000001)); }
}
"@
Hdr 'C4) v13 - กด ตกลง ที่กล่อง modal ก่อน แล้วจึงพิมพ์'
& {
    try { Add-Type -TypeDefinition $src10 -ErrorAction Stop } catch { Log ('    FAIL: ' + $_.Exception.Message); return }
    $game = Get-Process -Name 'MiniA' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $game) { Log '    ไม่พบเกม'; return }
    $h = $game.MainWindowHandle
    Log ('    ' + [GA]::Prep($h)); Start-Sleep -Milliseconds 800
    Shot 'v13-00-before'
    foreach ($pt in @(@(518,427), @(634,427), @(560,485))) {
        Log ('    PostMessage คลิก (' + $pt[0] + ',' + $pt[1] + ')')
        [GA]::WmClick($h, $pt[0], $pt[1])
        Start-Sleep -Milliseconds 900
        Shot ('v13-click-' + $pt[0] + '_' + $pt[1])
    }
    Log '    พิมพ์ชื่อผู้ใช้'
    [GA]::WmClick($h, 500, 292)
    [GA]::WmText($h, 'test01'); Start-Sleep -Seconds 1; Shot 'v13-01-id'
    Log '    พิมพ์รหัสผ่าน'
    [GA]::WmClick($h, 480, 468)
    [GA]::WmText($h, 'test1234'); Start-Sleep -Seconds 1; Shot 'v13-02-pw'
    [GA]::WmClick($h, 560, 485); Start-Sleep -Seconds 4; Shot 'v13-03'
    [GA]::WmEnter($h); Start-Sleep -Seconds 4; Shot 'v13-04'
    foreach ($k in 1..3) { Start-Sleep -Seconds 8; Shot ('v13-1' + $k) }
}
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
