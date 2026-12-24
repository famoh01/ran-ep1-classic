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
Hdr 'C4) ล็อกอิน v6 - เขียนข้อความลงช่อง Edit โดยตรง'
$src6 = @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class G6 {
  [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr child, string cls, string win);
  [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, string l);
  [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EP cb, IntPtr p);
  [DllImport("user32.dll", CharSet = CharSet.Auto)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Auto)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] static extern bool EnumWindows(EP cb, IntPtr p);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  delegate bool EP(IntPtr h, IntPtr p);
  static uint _pid; static List<string> _ls;
  static bool OnC(IntPtr h, IntPtr p) {
    StringBuilder c = new StringBuilder(128); GetClassName(h, c, 128);
    StringBuilder t = new StringBuilder(128); GetWindowText(h, t, 128);
    _ls.Add("    child [" + c + "] id=" + h.ToInt64() + " '" + t + "'"); return true; }
  static bool OnT(IntPtr h, IntPtr p) {
    uint pid; GetWindowThreadProcessId(h, out pid);
    if (pid == _pid) { StringBuilder c = new StringBuilder(128); GetClassName(h, c, 128);
      _ls.Add("TOP [" + c + "] hwnd=" + h.ToInt64()); EnumChildWindows(h, new EP(OnC), IntPtr.Zero); }
    return true; }
  public static string[] Tree(uint pid) { _pid = pid; _ls = new List<string>(); EnumWindows(new EP(OnT), IntPtr.Zero); return _ls.ToArray(); }
  public static IntPtr FindEdit(IntPtr mainH) {
    IntPtr e = FindWindowEx(mainH, IntPtr.Zero, "Edit", null);
    return e; }
  public static string SetText(IntPtr edit, string s) {
    SendMessage(edit, 0x000C, IntPtr.Zero, s);   // WM_SETTEXT
    System.Threading.Thread.Sleep(300);
    StringBuilder t = new StringBuilder(256); GetWindowText(edit, t, 256);
    return "edit_now='" + t + "'"; }
  public static void Click(int x, int y) {
    SetCursorPos(x, y); System.Threading.Thread.Sleep(250);
    mouse_event(0x0002, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(120);
    mouse_event(0x0004, 0, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(450); }
  public static void Enter() { keybd_event(0x0D, 0, 0, IntPtr.Zero); System.Threading.Thread.Sleep(90);
    keybd_event(0x0D, 0, 2, IntPtr.Zero); System.Threading.Thread.Sleep(200); }
  public static void Prep(IntPtr h) {
    ShowWindow(h, 9); SetWindowPos(h, IntPtr.Zero, 0, 0, 1024, 768, 0x0040);
    keybd_event(0x12, 0, 0, IntPtr.Zero); keybd_event(0x12, 0, 2, IntPtr.Zero);
    System.Threading.Thread.Sleep(150); SetForegroundWindow(h); System.Threading.Thread.Sleep(400); }
}
"@
& {
    try { Add-Type -TypeDefinition $src6 -ErrorAction Stop; Log '    คอมไพล์ OK' } catch { Log ('    FAIL: ' + $_.Exception.Message); return }
    $game = Get-Process -Name 'MiniA' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $game) { Log '    ไม่พบเกม'; return }
    $main = $game.MainWindowHandle
    [G6]::Prep($main)
    Log '    --- หน้าต่าง + child ---'
    [G6]::Tree([uint32]$game.Id) | Select-Object -First 20 | ForEach-Object { Log ('      ' + $_) }

    $edit = [G6]::FindEdit($main)
    Info ('Edit hwnd = ' + $edit.ToInt64())
    if ($edit -ne [IntPtr]::Zero) {
        Log '    [1] ใส่ชื่อผู้ใช้ test01'
        Log ('        ' + [G6]::SetText($edit, 'test01'))
        Start-Sleep -Milliseconds 800; Shot 'v6-01-id'
        Log '    [2] กด Enter'
        [G6]::Enter(); Start-Sleep -Seconds 3; Shot 'v6-02-after-id'
        Log '    [3] ใส่รหัสผ่าน test1234'
        Log ('        ' + [G6]::SetText($edit, 'test1234'))
        Start-Sleep -Milliseconds 800; Shot 'v6-03-pw'
        Log '    [4] กด Enter'
        [G6]::Enter(); Start-Sleep -Seconds 4; Shot 'v6-04-after-pw'
        Log '    [5] ถ้ายังไม่ไป กด Enter อีก 2 ครั้ง'
        [G6]::Enter(); Start-Sleep -Seconds 2; [G6]::Enter(); Start-Sleep -Seconds 3
        Shot 'v6-05-more'
        foreach ($k in 1..4) { Start-Sleep -Seconds 8; Shot ('v6-1' + $k) }
    } else { Log '    ไม่พบช่อง Edit' }
    try { $game.Refresh(); Info ('ram=' + [math]::Round($game.WorkingSet64/1MB) + 'MB resp=' + $game.Responding) } catch { }
}
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
