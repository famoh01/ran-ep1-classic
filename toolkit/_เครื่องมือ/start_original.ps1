param(
    [Parameter(Mandatory=$true)][string]$ServerDir,
    [string]$Ip = '127.0.0.1',
    [int]$WaitSession = 60,
    [int]$WaitField = 300,
    [int]$WaitAgent = 180,
    [int]$WaitLogin = 120
)
$ErrorActionPreference = 'Continue'
Set-Location $ServerDir
$logFile = Join-Path $ServerDir '_บันทึก_เปิดเซิร์ฟเวอร์.txt'
try { Remove-Item -LiteralPath $logFile -Force -ErrorAction SilentlyContinue } catch { }
function Say($m, $c = 'Gray') {
    Write-Host $m -ForegroundColor $c
    try { Add-Content -LiteralPath $logFile -Value $m -Encoding UTF8 } catch { }
}

Write-Host ''
Say '=====================================================================' 'White'
Say '  Ran Online EP1  -  เปิดเซิร์ฟเวอร์ชุดเดิม (กดปุ่ม Start/Connect ให้เอง)' 'White'
Say '=====================================================================' 'White'

$w32src = @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class OrigW32 {
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc cb, IntPtr p);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumWindowsProc cb, IntPtr p);
  [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll")] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  delegate bool EnumWindowsProc(IntPtr h, IntPtr p);
  const uint BM_CLICK = 0x00F5;
  static uint _pid; static string _want; static List<string> _done; static List<string> _texts;
  static string Txt(IntPtr h) {
    int n = GetWindowTextLength(h); if (n <= 0) return null;
    StringBuilder sb = new StringBuilder(n + 2); GetWindowText(h, sb, sb.Capacity); return sb.ToString();
  }
  static bool OnChild(IntPtr h, IntPtr p) {
    string t = Txt(h);
    if (t == null) return true;
    string n = t.Replace("&", "").Trim().ToLower();
    if (_want != null && n == _want) { PostMessage(h, BM_CLICK, IntPtr.Zero, IntPtr.Zero); _done.Add(t); }
    if (_texts != null && _texts.Count < 40 && n.Length > 0) _texts.Add(t);
    return true;
  }
  static bool OnTop(IntPtr h, IntPtr p) {
    uint pid; GetWindowThreadProcessId(h, out pid);
    if (pid == _pid) {
      string t = Txt(h);
      if (_texts != null && t != null && t.Trim().Length > 0) _texts.Add("[หน้าต่าง] " + t);
      EnumChildWindows(h, new EnumWindowsProc(OnChild), IntPtr.Zero);
    }
    return true;
  }
  public static string[] Click(uint pid, string want) {
    _pid = pid; _want = want.Replace("&", "").Trim().ToLower(); _done = new List<string>(); _texts = null;
    EnumWindows(new EnumWindowsProc(OnTop), IntPtr.Zero);
    return _done.ToArray();
  }
  public static string[] Texts(uint pid) {
    _pid = pid; _want = null; _done = new List<string>(); _texts = new List<string>();
    EnumWindows(new EnumWindowsProc(OnTop), IntPtr.Zero);
    return _texts.ToArray();
  }
}
'@
$hasW32 = $true
try { Add-Type -TypeDefinition $w32src -ErrorAction Stop } catch { $hasW32 = $false; Say ('  [X] คอมไพล์ตัวกดปุ่มไม่สำเร็จ: ' + $_.Exception.Message) 'Red' }

function ClickBtn($p, $text) {
    if (-not $hasW32) { return $false }
    try { if (-not $p.Responding) { return $false } } catch { return $false }
    try {
        $r = [OrigW32]::Click([uint32]$p.Id, $text)
        if ($r.Count -gt 0) { Say ("      กดปุ่ม '" + $r[0] + "' แล้ว") 'DarkGray'; return $true }
    } catch { }
    return $false
}

function TcpTest($port) {
    try { $c = New-Object Net.Sockets.TcpClient; $ok = $c.ConnectAsync('127.0.0.1', $port).Wait(2500) -and $c.Connected; $c.Close(); return $ok } catch { return $false }
}

# ตรวจ ODBC DSN ก่อน
$dsnMissing = @()
foreach ($n in 'RanUser', 'RanLog', 'RanGame1', 'RanShop') {
    if (-not (Get-OdbcDsn -Name $n -DsnType User -Platform '32-bit' -ErrorAction SilentlyContinue) -and
        -not (Get-OdbcDsn -Name $n -DsnType System -Platform '32-bit' -ErrorAction SilentlyContinue)) { $dsnMissing += $n }
}
if ($dsnMissing.Count -gt 0) {
    Say ('  [!] ขาด ODBC DSN: ' + ($dsnMissing -join ', ')) 'Yellow'
    Say '      รัน _เครื่องมือ\สร้าง_ODBC_DSN.bat ก่อน ไม่งั้น Field/Login จะขึ้น ODBC Connect Failed' 'Yellow'
} else { Say '  OK  ODBC DSN 32-bit ครบ 4 ตัว' 'Green' }

$plan = @(
    @{ exe = '[1].ServerSession.exe'; name = 'Session'; port = 6000; bufs = @('Start') },
    @{ exe = '[2].ServerField.exe';   name = 'Field';   port = 6103; bufs = @('Connect Session', 'Start') },
    @{ exe = '[3].ServerAgent.exe';   name = 'Agent';   port = 6104; bufs = @('Connect Session', 'Connect Field', 'Start') },
    @{ exe = '[4].ServerLogin.exe';   name = 'Login';   port = 6161; bufs = @('Connect Session', 'Start') }
)

Say ''
Say "--- เปิดเซิร์ฟเวอร์ (IP $Ip) ---" 'White'
$up = 0
$results = @()
foreach ($s in $plan) {
    $exePath = Join-Path $ServerDir $s.exe
    if (-not (Test-Path -LiteralPath $exePath)) { Say ("  [X] ไม่พบ " + $s.exe) 'Red'; $results += @{ n = $s.name; p = $s.port; ok = $false }; continue }
    if (Get-NetTCPConnection -State Listen -LocalPort $s.port -ErrorAction SilentlyContinue) {
        Say ("  --  " + $s.name + " เปิดอยู่แล้ว (พอร์ต " + $s.port + ")") 'DarkGray'
        $up++; $results += @{ n = $s.name; p = $s.port; ok = $true }; continue
    }
    try { $p = Start-Process -FilePath $exePath -WorkingDirectory $ServerDir -PassThru }
    catch { Say ("  [X] เปิด " + $s.name + " ไม่ได้: " + $_.Exception.Message) 'Red'; $results += @{ n = $s.name; p = $s.port; ok = $false }; continue }
    Say ("  -> " + $s.name + " (pid=" + $p.Id + ")") 'Cyan'
    Start-Sleep -Seconds 3
    foreach ($b in $s.bufs) { ClickBtn $p $b | Out-Null; Start-Sleep -Milliseconds 900 }

    $wait = switch ($s.name) { 'Session' { $WaitSession } 'Field' { $WaitField } 'Agent' { $WaitAgent } default { $WaitLogin } }
    $ok = $false
    for ($i = 0; $i -lt $wait; $i++) {
        if (Get-NetTCPConnection -State Listen -LocalPort $s.port -ErrorAction SilentlyContinue) { $ok = $true; break }
        if ($i -gt 0 -and $i % 30 -eq 0) {
            $extra = ''
            try { $extra = " (ram $([math]::Round($p.WorkingSet64/1MB)) MB)" } catch { }
            Say ("      ... " + $s.name + " ยังโหลดอยู่ รอมา $i วิ$extra") 'DarkYellow'
        }
        Start-Sleep -Seconds 1
    }
    if (-not $ok -and $hasW32) {
        Say ("      หน้าต่างของ " + $s.name + " แจ้งว่า:") 'Yellow'
        try { [OrigW32]::Texts([uint32]$p.Id) | Select-Object -First 10 | ForEach-Object { Say ('        ' + $_) 'DarkYellow' } } catch { }
    }
    if ($ok) { $up++; Say ("     OK  " + $s.name + " ฟังพอร์ต " + $s.port + $(if (TcpTest $s.port) { ' + ต่อ TCP ได้' } else { '' })) 'Green' }
    else { Say ("     [!] " + $s.name + " ไม่ฟังพอร์ต " + $s.port) 'Yellow' }
    $results += @{ n = $s.name; p = $s.port; ok = $ok }
}

Say ''
Say '=====================================================================' 'White'
Say '  สรุป' 'White'
Say '=====================================================================' 'White'
foreach ($r in $results) {
    if ($r.ok) { Say ("  [OK] {0,-8} พอร์ต {1}" -f $r.n, $r.p) 'Green' }
    else { Say ("  [--] {0,-8} พอร์ต {1} ไม่เปิด" -f $r.n, $r.p) 'Yellow' }
}
Say ''
if ($up -eq 4) {
    Say '  ครบ 4 ตัว! เปิด client (MiniA.exe ในโฟลเดอร์เดียวกัน) เข้าเล่นได้เลย' 'Green'
    Say '  - ถ้า client อยู่คนละเครื่อง: แก้ param.ini ให้ชี้ IP เครื่องนี้ พอร์ต 6161' 'Gray'
} else {
    Say '  ยังไม่ครบ - ดูข้อความ [X]/[!] ด้านบน (DSN / รหัส sa / ฐานข้อมูล ยังไม่ครบ)' 'Red'
}
Say ("  บันทึกผล: " + $logFile) 'DarkGray'
Say ''
if ($up -eq 4) { exit 0 } else { exit 1 }
