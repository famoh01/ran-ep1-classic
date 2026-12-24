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
Hdr 'C4) ล็อกอินอัตโนมัติ v4 (PostMessage + SendInput + คลิกปุ่ม)'
$src2 = @"
using System;
using System.Runtime.InteropServices;
public class G4 {
  [StructLayout(LayoutKind.Sequential)] struct KI { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr ex; }
  [StructLayout(LayoutKind.Sequential)] struct MI { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr ex; }
  [StructLayout(LayoutKind.Explicit)] struct UI { [FieldOffset(0)] public uint type; [FieldOffset(4)] public MI mi; [FieldOffset(4)] public KI ki; }
  [DllImport("user32.dll")] static extern uint SendInput(uint n, UI[] p, int cb);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern uint MapVirtualKey(uint vk, uint t);
  [DllImport("user32.dll")] static extern short VkKeyScan(char c);
  [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
  const uint SC = 8, KU = 2;
  public static string Focus(IntPtr h) {
    ShowWindow(h, 9); SetWindowPos(h, IntPtr.Zero, 0, 0, 1024, 768, 0x0040);
    keybd_event(0x12, 0, 0, IntPtr.Zero); keybd_event(0x12, 0, 2, IntPtr.Zero);
    System.Threading.Thread.Sleep(200); BringWindowToTop(h); SetForegroundWindow(h);
    System.Threading.Thread.Sleep(600);
    return "fg=" + (GetForegroundWindow() == h);
  }
  public static void Post(IntPtr h, string s) {
    foreach (char c in s) { PostMessage(h, 0x0102, (IntPtr)c, IntPtr.Zero); System.Threading.Thread.Sleep(70); }
  }
  static void KS(ushort vk, bool up) {
    UI u = new UI(); u.type = 1; u.ki.wVk = vk; u.ki.wScan = (ushort)MapVirtualKey(vk, 0); u.ki.dwFlags = up ? (SC | KU) : SC;
    SendInput(1, new UI[] { u }, Marshal.SizeOf(typeof(UI)));
  }
  public static void Key(ushort vk) { KS(vk, false); System.Threading.Thread.Sleep(60); KS(vk, true); System.Threading.Thread.Sleep(110); }
  public static void TypeText(string s) {
    foreach (char c in s) { short v = VkKeyScan(c); if (v == -1) continue;
      ushort vk = (ushort)(v & 0xFF); bool sh = ((v >> 8) & 1) != 0;
      if (sh) { KS(0x10, false); System.Threading.Thread.Sleep(40); }
      Key(vk);
      if (sh) KS(0x10, true); }
  }
  public static void Click(int x, int y) {
    SetCursorPos(x, y); System.Threading.Thread.Sleep(200);
    int w = GetSystemMetrics(0), h = GetSystemMetrics(1);
    int ax = (int)(x * 65535.0 / (w - 1)), ay = (int)(y * 65535.0 / (h - 1));
    UI d = new UI(); d.type = 0; d.mi.dx = ax; d.mi.dy = ay; d.mi.dwFlags = 0x8002;
    UI u = new UI(); u.type = 0; u.mi.dx = ax; u.mi.dy = ay; u.mi.dwFlags = 0x8004;
    SendInput(1, new UI[] { d }, Marshal.SizeOf(typeof(UI))); System.Threading.Thread.Sleep(150);
    SendInput(1, new UI[] { u }, Marshal.SizeOf(typeof(UI))); System.Threading.Thread.Sleep(400);
    PostMessage(0, 0, IntPtr.Zero, IntPtr.Zero);
  }
  public static void ClickWin(IntPtr h, int x, int y) {
    IntPtr lp = (IntPtr)((y << 16) | (x & 0xFFFF));
    PostMessage(h, 0x0200, IntPtr.Zero, lp);
    PostMessage(h, 0x0201, (IntPtr)1, lp);
    PostMessage(h, 0x0202, IntPtr.Zero, lp);
    System.Threading.Thread.Sleep(300);
  }
}
"@
& {
    try { Add-Type -TypeDefinition $src2 -ErrorAction Stop; Log '    คอมไพล์ตัวอินพุต OK' } catch { Log ('    Add-Type FAIL: ' + $_.Exception.Message); return }
    $game = Get-Process -Name 'MiniA' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $game) { Log '    ไม่พบโปรเซสเกม'; return }
    $h = $game.MainWindowHandle
    Log ('    โฟกัส: ' + [G4]::Focus($h))
    Start-Sleep -Milliseconds 800; Shot 'v4-00'
    Log '    [1] คลิกช่องชื่อผู้ใช้ + PostMessage test01'
    [G4]::Click(500, 292); Start-Sleep -Milliseconds 400
    [G4]::Post($h, 'test01'); Start-Sleep -Seconds 1; Shot 'v4-01-post-id'
    Log '    [2] SendInput พิมพ์เพิ่ม'
    [G4]::TypeText('test01'); Start-Sleep -Seconds 1; Shot 'v4-02-type-id'
    Log '    [3] คลิกช่องรหัส + PostMessage/SendInput'
    [G4]::Click(500, 485); Start-Sleep -Milliseconds 400
    [G4]::Post($h, 'test1234'); Start-Sleep -Milliseconds 600
    [G4]::TypeText('test1234'); Start-Sleep -Seconds 1; Shot 'v4-03-pw'
    Log '    [4] คลิกปุ่มตกลงล่าง (560,485)'
    [G4]::Click(560, 485); Start-Sleep -Seconds 2; Shot 'v4-04-ok1'
    Log '    [5] คลิกปุ่มตกลงในกล่อง (518,427)'
    [G4]::Click(518, 427); Start-Sleep -Seconds 2; Shot 'v4-05-ok2'
    Log '    [6] กด Enter'
    [G4]::Key(0x0D); Start-Sleep -Seconds 3; Shot 'v4-06-enter'
    foreach ($k in 1..4) { Start-Sleep -Seconds 8; Shot ('v4-1' + $k) }
    try { $game.Refresh(); Info ('สถานะเกม: ram=' + [math]::Round($game.WorkingSet64/1MB) + 'MB resp=' + $game.Responding) } catch { }
}
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
