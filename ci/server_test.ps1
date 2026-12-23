$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$out = Join-Path (Get-Location) 'out'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$report = New-Object System.Collections.Generic.List[string]
$script:fail = 0
$script:pass = 0

function Log($m) { Write-Host $m; $report.Add([string]$m) }
function Hdr($m) { Log ''; Log ('=== ' + $m) }
function Check($cond, $msg, $detail = '') {
    if ($cond) { $script:pass++; Log ("  PASS  $msg" + $(if ($detail) { "   [$detail]" } else { '' })) }
    else { $script:fail++; Log ("  FAIL  $msg" + $(if ($detail) { "   [$detail]" } else { '' })) }
}
function Info($msg, $detail = '') { Log ("  INFO  $msg" + $(if ($detail) { "   [$detail]" } else { '' })) }
function TP($p) { return (Test-Path -LiteralPath $p) }


# ดึงข้อความทุกหน้าต่างของ process (ไว้ดู error dialog ที่เด้งขึ้นมา)
$win32 = @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class W32 {
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr hWnd, EnumWindowsProc lpEnumFunc, IntPtr lParam);
  [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr hWnd);
  [DllImport("user32.dll")] static extern int GetWindowText(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);
  const uint BM_CLICK = 0x00F5;
  delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
  static string Txt(IntPtr h) {
    int n = GetWindowTextLength(h); if (n <= 0) return null;
    var sb = new StringBuilder(n + 2); GetWindowText(h, sb, sb.Capacity); return sb.ToString();
  }
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int n);
  public static void Focus(uint pid) {
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid) { ShowWindow(h, 9); SetForegroundWindow(h); }
      return true;
    }, IntPtr.Zero);
  }
  public static string[] ClickAll(uint pid, string want) {
    var done = new List<string>();
    string w = want.Replace("&", "").ToLower();
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid) {
        EnumChildWindows(h, (c, l2) => {
          var t = Txt(c);
          if (t != null && t.Replace("&", "").Trim().ToLower() == w) {
            PostMessage(c, BM_CLICK, IntPtr.Zero, IntPtr.Zero);
            done.Add(want + " (" + t + ")");
          }
          return true;
        }, IntPtr.Zero);
      }
      return true;
    }, IntPtr.Zero);
    return done.ToArray();
  }
  public static string[] ForPid(uint pid) {
    var res = new List<string>();
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid) {
        var t = Txt(h);
        if (!string.IsNullOrWhiteSpace(t)) res.Add("[top] " + t);
        EnumChildWindows(h, (c, l2) => {
          var ct = Txt(c);
          if (!string.IsNullOrWhiteSpace(ct)) res.Add("[child] " + ct);
          return true;
        }, IntPtr.Zero);
      }
      return true;
    }, IntPtr.Zero);
    return res.ToArray();
  }
}
'@
$W32ok = $true
try { Add-Type -TypeDefinition $win32 -ErrorAction Stop } catch { $W32ok = $false; Log "  เพิ่ม Win32 helper ไม่ได้: $($_.Exception.Message)" }
function IsResp($p) { try { $p.Refresh(); return $p.Responding } catch { return $false } }
function Shot($tag) {
    try {
        if (-not ('System.Windows.Forms.SystemInformation' -as [type])) { Add-Type -AssemblyName System.Windows.Forms, System.Drawing }
        $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)
        $bmp.Save("$out\shot-$tag.png")
        $bmp.Dispose(); $g.Dispose()
        Log "    บันทึกภาพหน้าจอ shot-$tag.png"
    } catch { Log "    ถ่ายภาพไม่ได้: $($_.Exception.Message)" }
}
function RunPS($script, $args, $timeoutSec) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$script`" $args"
    $psi.RedirectStandardOutput = $true; $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $pr = [Diagnostics.Process]::Start($psi)
    if (-not $pr.WaitForExit($timeoutSec * 1000)) { try { $pr.Kill() } catch { }; return @('TIMEOUT') }
    return ($pr.StandardOutput.ReadToEnd() -split "`r?`n" | Where-Object { $_ -ne '' })
}
function ClickBtn($pid_, $text, $tag, $proc) {
    if (-not $W32ok) { return }
    if ($proc -and -not (IsResp $proc)) { Log ("    [" + $tag + "] หน้าต่างไม่ตอบสนอง - ข้ามกดปุ่ม $text"); return }
    try {
        $r = [W32]::ClickAll([uint32]$pid_, $text)
        if ($r.Count -gt 0) { Log ("    [" + $tag + "] กดปุ่ม: " + ($r -join ', ')) }
        else { Log ("    [" + $tag + "] ไม่พบปุ่ม '$text'") }
    } catch { Log ("    [" + $tag + "] กดปุ่ม $text ไม่ได้: " + $_.Exception.Message) }
}
function DumpWindows($pid_, $tag, $proc) {
    if (-not $W32ok) { return }
    if ($proc -and -not (IsResp $proc)) { Log ("    [" + $tag + "] (หน้าต่างไม่ตอบสนอง อ่านข้อความไม่ได้)"); return }
    try { [W32]::ForPid([uint32]$pid_) | ForEach-Object { Log ("    [" + $tag + "] " + $_) } } catch { }
}

$hdr  = @{ Authorization = "Bearer $env:GH_TOKEN"; Accept = 'application/vnd.github+json' }
$dl   = @{ Authorization = "Bearer $env:GH_TOKEN"; Accept = 'application/octet-stream' }
$repo = $env:GITHUB_REPOSITORY
$S    = '.\SQLEXPRESS'
$dbdir = 'C:\ProgramData\EP1DB'

Hdr '1) ดาวน์โหลดชุดเซิร์ฟเวอร์จาก release'
$rels = @()
try { $rels = Invoke-RestMethod -Headers $hdr "https://api.github.com/repos/$repo/releases" } catch { Log "  อ่าน release ไม่ได้: $($_.Exception.Message)" }
$asset = $null; $clientAsset = $null
foreach ($r in $rels) { foreach ($a in $r.assets) {
    if ($a.name -eq 'EP1-Server-oneclick.zip') { $asset = $a }
    if ($a.name -eq 'Ran-Online-EP1.zip')      { $clientAsset = $a }
} }
Check ($null -ne $asset) 'พบ asset EP1-Server-oneclick.zip' ($(if ($asset) { "$($asset.size) ไบต์" } else { '' }))
if (-not $asset) { $report | Out-File "$out\report.txt" -Encoding utf8; exit 1 }

$zip = Join-Path $env:RUNNER_TEMP 'srv.zip'
Invoke-WebRequest -Uri $asset.url -Headers $dl -OutFile $zip
$srv = Join-Path $env:RUNNER_TEMP 'srv'
Expand-Archive -Path $zip -DestinationPath $srv -Force
Check (TP "$srv\RUN_EP1.bat") 'แตก zip ได้ มี RUN_EP1.bat'
foreach ($f in '[1]SvrSession.exe', '[2]SvrField.exe', '[3]SvrAgent.exe', '[4]SvrLogin.exe') {
    Check (TP (Join-Path $srv $f)) "มีไฟล์ $f"
}
foreach ($d in 'mfc71.dll', 'msvcp71.dll', 'msvcr71.dll', 'd3dx9_26.dll', 'tbb.dll', 'dbghelp.dll', 'BugTrap.dll') {
    Check (TP (Join-Path $srv $d)) "มี DLL $d"
}

Hdr '2) รัน TEST_ตรวจระบบ.bat ของจริง'
$tb = & cmd.exe /c "echo. | `"$srv\_เครื่องมือ\TEST_ตรวจระบบ.bat`"" 2>&1
($tb | Out-String) | Out-File "$out\test-ตรวจระบบ.txt" -Encoding utf8
$tb | ForEach-Object { Log ('    ' + $_) }

Hdr '3) d3dxof.dll (ของ DirectX 9) — ตัวเตือน ไม่ใช่ตัวบล็อก'
$dxofSys = TP (Join-Path $env:WINDIR 'System32\d3dxof.dll')
$dxofLoc = TP (Join-Path $srv 'd3dxof.dll')
Log "  System32\d3dxof.dll = $dxofSys ; ในชุด = $dxofLoc"
if (-not ($dxofSys -or $dxofLoc)) { Info 'ไม่มี d3dxof.dll (จะดูจากผลรันจริงว่า Field/Agent ยังเปิดได้ไหม)' }

Hdr '4) SQL Server'
$svc = Get-Service -Name 'MSSQL*' -ErrorAction SilentlyContinue
if (-not $svc) {
    Log '  ไม่พบ SQL Server -> ติดตั้ง sql-server-express'
    & choco install sql-server-express -y --no-progress --limit-output 2>&1 | Tee-Object -FilePath "$out\choco-sql.log" | Select-Object -Last 6 | ForEach-Object { Log ('    ' + $_) }
    Start-Sleep -Seconds 20
    $svc = Get-Service -Name 'MSSQL*' -ErrorAction SilentlyContinue
}
Check ($null -ne $svc) 'มี service SQL Server' (($svc | ForEach-Object { $_.Name + '=' + $_.Status }) -join ', ')
if ($svc) { $svc | ForEach-Object { if ($_.Status -ne 'Running') { Start-Service $_.Name -ErrorAction SilentlyContinue } } }

$instKey = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL'
$instName = $null
try {
    $p = Get-ItemProperty $instKey -ErrorAction Stop
    $instName = ($p.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | Select-Object -First 1).Name
} catch { Log "  อ่าน registry instance ไม่ได้: $($_.Exception.Message)" }
if ($instName) {
    $iid = (Get-ItemProperty $instKey).$instName
    Set-ItemProperty "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\$iid\MSSQLServer" -Name LoginMode -Value 2 -ErrorAction SilentlyContinue
    Restart-Service "MSSQL`$$instName" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 15
    $S = ".\$instName"
    Info "instance = $instName (mixed mode)"
}
$sqlcmd = (Get-ChildItem 'C:\Program Files\Microsoft SQL Server' -Recurse -Filter sqlcmd.exe -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
if (-not $sqlcmd) { $sqlcmd = 'sqlcmd' }
Info "sqlcmd = $sqlcmd"
$r = & $sqlcmd -S $S -E -b -Q "ALTER LOGIN sa WITH PASSWORD=N'$($env:SA_PW)'; ALTER LOGIN sa ENABLE;" 2>&1
Log ("  ตั้งรหัส sa -> " + ($r -join ' '))
$saOk = $false
for ($i = 0; $i -lt 6; $i++) {
    $r = & $sqlcmd -S $S -U sa -P $env:SA_PW -b -Q "SELECT 1" 2>&1
    if ($LASTEXITCODE -eq 0) { $saOk = $true; break }
    Start-Sleep -Seconds 5
}
Check $saOk 'ล็อกอิน sa ได้ (mixed mode + รหัสถูก)' (($r | Select-Object -First 1) -join ' ')

Hdr '5) Restore ฐานข้อมูล 4 ตัว (RESTORE FILELISTONLY + WITH MOVE)'
New-Item -ItemType Directory -Force -Path $dbdir | Out-Null
Copy-Item -LiteralPath (Join-Path $srv 'Database') -Destination $dbdir -Recurse -Force -ErrorAction SilentlyContinue
Get-ChildItem -LiteralPath $dbdir -Recurse -Filter *.bak | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $dbdir -Force }
& icacls $dbdir /grant 'Everyone:(OI)(CI)R' /T 2>&1 | Out-Null
Info "คัดลอก .bak ไป $dbdir"

$prop = (& $sqlcmd -S $S -E -h -1 -W -Q "SET NOCOUNT ON; SELECT CAST(SERVERPROPERTY('ProductVersion') AS varchar(50)) + ' | ' + CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS varchar(300)) + ' | ' + CAST(SERVERPROPERTY('InstanceDefaultLogPath') AS varchar(300))" 2>&1) -join ''
Info "SQL: $prop"
$parts = $prop -split '\|'
$dataPath = if ($parts.Count -ge 2) { $parts[1].Trim() } else { '' }
$logPath  = if ($parts.Count -ge 3) { $parts[2].Trim() } else { $dataPath }
$dataPath = $dataPath.TrimEnd('\'); $logPath = $logPath.TrimEnd('\')
if (-not $dataPath) { $dataPath = 'C:\ProgramData\EP1DB'; $logPath = $dataPath }
Info "dataPath=$dataPath  logPath=$logPath"

foreach ($db in 'RanUser', 'RanGame1', 'RanLog', 'RanShop') {
    $bak = Join-Path $dbdir "$db.bak"
    Check (TP $bak) "มีไฟล์สำรอง $db.bak"
    $hl = & $sqlcmd -S $S -E -h -1 -W -s '|' -Q "SET NOCOUNT ON; RESTORE HEADERONLY FROM DISK=N'$bak'" 2>&1
    Check ($LASTEXITCODE -eq 0) "อ่านหัวไฟล์สำรอง $db ได้ (SQL มองเห็นไฟล์)" (($hl | Select-Object -First 1) -join ' ')
    $fl = & $sqlcmd -S $S -E -h -1 -W -s '|' -Q "SET NOCOUNT ON; RESTORE FILELISTONLY FROM DISK=N'$bak'" 2>&1
    $moves = @()
    foreach ($line in $fl) {
        if ($line -match '^\s*$') { continue }
        $f = $line -split '\|'
        if ($f.Count -lt 3) { continue }
        $lname = $f[0].Trim(); $ftype = $f[2].Trim()
        if ($ftype -eq 'D' -or $ftype -eq 'L') {
            $ext = if ($ftype -eq 'D') { '.mdf' } else { '.ldf' }
            $dir = if ($ftype -eq 'D') { $dataPath } else { $logPath }
            $safe = ($lname -replace '[^A-Za-z0-9_]', '_')
            $moves += "MOVE N'$lname' TO N'$dir\${db}_$safe$ext'"
        }
    }
    Info ("logical files ของ $db : " + ($moves -join ' ; '))
    $q = "RESTORE DATABASE [$db] FROM DISK=N'$bak' WITH REPLACE, RECOVERY"
    if ($moves.Count -gt 0) { $q += ', ' + ($moves -join ', ') }
    $r = & $sqlcmd -S $S -E -b -Q $q 2>&1
    $tail = ($r | Where-Object { $_ -match 'processed|Msg |Error' } | Select-Object -Last 2) -join ' | '
    Check ($LASTEXITCODE -eq 0) "restore $db" $tail
}
$r = & $sqlcmd -S $S -U sa -P $env:SA_PW -d RanUser -b -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.tables" 2>&1
Check ($LASTEXITCODE -eq 0) 'sa อ่านตารางใน RanUser ได้' (($r -join ' ').Trim())

Hdr '6) ODBC DSN 32-bit + ทดสอบต่อจากโปรแกรม 32-bit จริง'
foreach ($n in 'RanUser', 'RanLog', 'RanGame1', 'RanShop') {
    $has = $null
    try { $has = Get-OdbcDsn -Name $n -DsnType System -Platform '32-bit' -ErrorAction Stop } catch { }
    if (-not $has) {
        try { Add-OdbcDsn -Name $n -DriverName 'SQL Server' -DsnType System -Platform '32-bit' -SetPropertyValue @("Server=$S", "Database=$n") -ErrorAction Stop } catch { Log "  สร้าง DSN $n ไม่ได้: $($_.Exception.Message)" }
    }
    $has = $null
    try { $has = Get-OdbcDsn -Name $n -DsnType System -Platform '32-bit' -ErrorAction Stop } catch { }
    Check ($null -ne $has) "มี DSN $n (32-bit)"
}
$probe = Join-Path $env:RUNNER_TEMP 'odbc_probe.ps1'
@"
try{
  `$c = New-Object System.Data.Odbc.OdbcConnection('DSN=RanUser;Uid=sa;Pwd=$($env:SA_PW)')
  `$c.Open(); `$cmd = `$c.CreateCommand(); `$cmd.CommandText='SELECT COUNT(*) FROM sys.tables'
  `$n = `$cmd.ExecuteScalar(); `$c.Close(); Write-Output ('OK tables=' + `$n)
}catch{ Write-Output ('ERR ' + `$_.Exception.Message) }
"@ | Out-File $probe -Encoding ascii
$r32 = & "$env:WINDIR\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $probe 2>&1
Check ($r32 -join ' ' -match 'OK') 'โปรแกรม 32-bit ต่อผ่าน DSN RanUser ด้วย sa ได้ (แบบเดียวกับที่เซิร์ฟเวอร์ทำ)' (($r32 -join ' ').Trim())

Hdr '7) เตรียม data\map จาก client'
$mapOk = TP "$srv\data\map\w_city_01.wld"
if (-not $mapOk -and $clientAsset) {
    Info "ดาวน์โหลด client $([math]::Round($clientAsset.size/1MB)) MB"
    $cz = Join-Path $env:RUNNER_TEMP 'client.zip'
    try {
        Invoke-WebRequest -Uri $clientAsset.url -Headers $dl -OutFile $cz
        $sevenZip = (Get-Command 7z.exe -ErrorAction SilentlyContinue).Source
        if (-not $sevenZip) { $sevenZip = 'C:\Program Files\7-Zip\7z.exe' }
        & $sevenZip x -y "-o$srv" $cz 'data\map\*' 2>&1 | Select-Object -Last 2 | ForEach-Object { Log ('    ' + $_) }
    } catch { Log "  ดาวน์โหลด/แตก client ไม่ได้: $($_.Exception.Message)" }
    $mapOk = TP "$srv\data\map\w_city_01.wld"
}
Check $mapOk 'มี data\map (ไฟล์ .wld) ให้ FieldServer'

Hdr '8) เขียน IP/รหัสลง cfg ด้วยสคริปต์ของชุดจริง'
& "$srv\_เครื่องมือ\apply_cfg.ps1" -Ip '127.0.0.1' -Pw $env:SA_PW
$cfgTxt = Get-Content -LiteralPath "$srv\cfg\[3]SvrAgent.ini" -Encoding Default
$cfgTxt | Where-Object { $_ -match '^(server_ip|session_server|field_server|user_odbc_pass)' } | ForEach-Object { Log ('    ' + $_.Trim()) }
Check (($cfgTxt -join "`n") -notmatch 'YOUR_SERVER_IP|YOUR_DB_PASSWORD') 'cfg ไม่เหลือค่า placeholder แล้ว'
Check (($cfgTxt -join "`n") -match 'field_server 0 0 RanEP1_Field\s+127\.0\.0\.1\s+3004') 'field_server ยังมีพอร์ต 3004 ครบ'

Hdr '9) เปิดเซิร์ฟเวอร์ 4 ตัวจริง + กดปุ่ม Connect/Start (รอทีละตัว)'
function WaitPort($port, $secs, $proc, $tag) {
    $last = -1
    for ($i = 0; $i -lt $secs; $i++) {
        if (Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue) { return $true }
        if ($proc -and ($i % 10 -eq 0) -and (CrashDlg $proc.Id)) {
            Log "      [$tag] *** พบ dialog BugTrap (crash) ที่ t=$i วิ ***"
            try { [W32]::ClickAll([uint32]$proc.Id, 'More') | Out-Null } catch { }
            Start-Sleep -Seconds 3
            try { [W32]::ForPid([uint32]$proc.Id) | ForEach-Object { Log ("      [$tag] " + $_) } } catch { }
            Start-Sleep -Milliseconds 500
            Shot "$tag-crash"
            return $false
        }
        if ($proc -and ($i % 30 -eq 0)) {
            try {
                $proc.Refresh()
                $cpu = [math]::Round($proc.TotalProcessorTime.TotalSeconds, 1)
                $ws = [math]::Round($proc.WorkingSet64 / 1MB)
                Log "      [$tag] t=$i วิ  cpu=${cpu}s  ram=${ws}MB  responding=$($proc.Responding)"
            } catch { }
        }
        Start-Sleep -Seconds 1
    }
    return $false
}
try {
    foreach ($ex in 'SvrField.exe', 'SvrAgent.exe') {
        $k = "HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps\$ex"
        New-Item -Path $k -Force -ErrorAction SilentlyContinue | Out-Null
        New-ItemProperty -Path $k -Name DumpFolder -Value 'C:\dumps' -PropertyType ExpandString -Force | Out-Null
        New-ItemProperty -Path $k -Name DumpType -Value 2 -PropertyType DWord -Force | Out-Null
    }
    New-Item -ItemType Directory -Path 'C:\dumps' -Force -ErrorAction SilentlyContinue | Out-Null
    Info 'เปิด WER LocalDumps -> C:\dumps'
} catch { Log "  ตั้ง WER ไม่ได้: $($_.Exception.Message)" }

function CrashDlg($pid_) {
    if (-not $W32ok) { return $false }
    try { $w = [W32]::ForPid([uint32]$pid_); return ($w -join ' ') -match 'crash has been detected' } catch { return $false }
}

$plan = @(
    @{ exe = '[1]SvrSession.exe'; name = 'Session'; port = 3000; bufs = @('Start');                                          wait = 60 },
    @{ exe = '[2]SvrField.exe';   name = 'Field';   port = 3004; bufs = @('Connect Session', 'Start');                      wait = 300 },
    @{ exe = '[3]SvrAgent.exe';   name = 'Agent';   port = 3003; bufs = @('Connect Session', 'Connect Field', 'Start');     wait = 240 },
    @{ exe = '[4]SvrLogin.exe';   name = 'Login';   port = 8123; bufs = @('Connect Session', 'Start');                      wait = 90 }
)
$procs = @{}
foreach ($s in $plan) {
    $exePath = Join-Path $srv $s.exe
    try { $procs[$s.name] = Start-Process -FilePath $exePath -WorkingDirectory $srv -PassThru; Info "เปิด $($s.name) (pid=$($procs[$s.name].Id))" }
    catch { Log "  start $($s.name) ไม่ได้: $($_.Exception.Message)"; continue }
    Start-Sleep -Seconds 3
    $p = $procs[$s.name]
    foreach ($b in $s.bufs) {
        $respBefore = IsResp $p
        ClickBtn $p.Id $b $s.name $p
        $states = @()
        for ($k = 0; $k -lt 8; $k++) { Start-Sleep -Milliseconds 400; $states += $(if (IsResp $p) { 'R' } else { 'X' }) }
        $after = IsResp $p
        Info "กด '$b' -> responding ก่อน=$respBefore หลัง=$after  (ยิงตรวจ 8 ครั้ง: $($states -join ''))"
        if (-not $after) {
            Info "'$b' ทำให้หน้าต่างค้าง -> ลองกด Pause/Execute เพื่อปลดล็อก"
            ClickBtn $p.Id 'Pause' $s.name $p; Start-Sleep -Seconds 2
            ClickBtn $p.Id 'Execute' $s.name $p; Start-Sleep -Seconds 2
            Info "responding หลังลองปลดล็อก = $(IsResp $p)"
            break
        }
    }
    Start-Sleep -Seconds 2
    Shot $s.name
    $listen = WaitPort $s.port $s.wait $p $s.name
    $detail = ''
    try { $p.Refresh(); $detail = "alive=$(-not $p.HasExited) responding=$($p.Responding) title='$($p.MainWindowTitle)'" } catch { }
    Check $listen "$($s.name) ฟังพอร์ต $($s.port) (รอสูงสุด $($s.wait) วิ)" $detail
    if (-not $listen) {
        DumpWindows $p.Id $s.name $p
        if ($s.name -eq 'Agent') {
            Info 'Agent ยังไม่ฟัง - ลองกด Connect Field + Start ซ้ำ'
            ClickBtn $p.Id 'Connect Field' $s.name $p
            Start-Sleep -Milliseconds 1200
            ClickBtn $p.Id 'Start' $s.name $p
            $listen = WaitPort $s.port 120 $p $s.name
            Check $listen "Agent ฟังพอร์ต $($s.port) หลังกดซ้ำ" ''
        }
    }
}
Hdr '9.5) ทดลอง: ปิด Field แล้วย้าย data\map ออก เพื่อดูว่า crash เกิดจากแมพของ client EP7 หรือไม่'
if (-not (Get-NetTCPConnection -State Listen -LocalPort 3004 -ErrorAction SilentlyContinue)) {
    if ($procs['Field'] -and -not $procs['Field'].HasExited) { try { Stop-Process -Id $procs['Field'].Id -Force } catch { } }
    Start-Sleep -Seconds 2
    $mapDir = Join-Path $srv 'data\map'
    $offDir = Join-Path $srv 'data\map_off'
    $moved = $false
    if (Test-Path -LiteralPath $mapDir) {
        try { Move-Item -LiteralPath $mapDir -Destination $offDir -Force; $moved = $true; Info 'ย้าย data\map -> data\map_off ชั่วคราว' }
        catch { Log "  ย้ายไม่ได้: $($_.Exception.Message)" }
    }
    $procs['Field'] = Start-Process -FilePath (Join-Path $srv '[2]SvrField.exe') -WorkingDirectory $srv -PassThru
    Info "เปิด Field ใหม่แบบไม่มีแมพ (pid=$($procs['Field'].Id))"
    Start-Sleep -Seconds 3
    ClickBtn $procs['Field'].Id 'Connect Session' 'Field' $procs['Field']
    Start-Sleep -Milliseconds 1200
    ClickBtn $procs['Field'].Id 'Start' 'Field' $procs['Field']
    $fOk = WaitPort 3004 150 $procs['Field'] 'Field(no-map)'
    Check $fOk 'Field ฟังพอร์ต 3004 เมื่อไม่มี data\map (ถ้า PASS = แมพ EP7 เป็นตัวทำ crash)'
    DumpWindows $procs['Field'].Id 'Field(no-map)' $procs['Field']
    if ($moved) { try { Remove-Item -LiteralPath $offDir -Recurse -Force -ErrorAction SilentlyContinue } catch { } }
}
Hdr '9.6) ทดลองหาไฟล์ที่ทำให้ Field crash (สลับ glogic.rcc / glogicserver.rcc)'
function TryField($label, $seconds) {
    $pp = Start-Process -FilePath (Join-Path $srv '[2]SvrField.exe') -WorkingDirectory $srv -PassThru
    Start-Sleep -Seconds 3
    ClickBtn $pp.Id 'Connect Session' $label $pp
    Start-Sleep -Milliseconds 1200
    ClickBtn $pp.Id 'Start' $label $pp
    $ok = WaitPort 3004 $seconds $pp $label
    Start-Sleep -Milliseconds 800
    Shot ("try-" + $label)
    try { [W32]::ForPid([uint32]$pp.Id) | ForEach-Object { Log ("      [" + $label + "] " + $_) } } catch { }
    if (-not $ok) { try { Stop-Process -Id $pp.Id -Force } catch { } }
    return $ok
}
$gPath = Join-Path $srv 'data\glogic\glogic.rcc'
$gsPath = Join-Path $srv 'data\glogicserver\glogicserver.rcc'
$stockG = Join-Path $PWD 'ci\stock\glogic.rcc'
$stockGS = Join-Path $PWD 'ci\stock\glogicserver.rcc'
Copy-Item -LiteralPath $gPath -Destination "$gPath.patchbak" -Force -ErrorAction SilentlyContinue
Copy-Item -LiteralPath $gsPath -Destination "$gsPath.patchbak" -Force -ErrorAction SilentlyContinue
$stockMap = Join-Path $PWD 'ci\stock\map.rcc'
$mapDir2 = Join-Path $srv 'data\map'
New-Item -ItemType Directory -Path $mapDir2 -Force -ErrorAction SilentlyContinue | Out-Null
Copy-Item -LiteralPath $stockMap -Destination (Join-Path $mapDir2 'map.rcc') -Force
Info ('ใส่ map.rcc (105KB) จากชุดเดิมลง data\map แล้ว: ' + ((Get-ChildItem -LiteralPath $mapDir2 | Measure-Object).Count) + ' ไฟล์ในโฟลเดอร์')
Log '  >>> ทดลอง D: map.rcc + glogic/glogicserver แพตช์ (ชุดที่ส่งให้ผู้ใช้)'
$okD = TryField 'D-map.rcc-patch' 90
Check $okD 'Field ขึ้นได้ด้วย map.rcc + ไฟล์แพตช์'
if (-not $okD) {
    Copy-Item -LiteralPath $stockG -Destination $gPath -Force
    Copy-Item -LiteralPath $stockGS -Destination $gsPath -Force
    Log '  >>> ทดลอง E: map.rcc + glogic/glogicserver ของเดิม'
    $okE = TryField 'E-map.rcc-stock' 90
    Check $okE 'Field ขึ้นได้ด้วย map.rcc + ไฟล์ของเดิม'
}
Copy-Item -LiteralPath "$gPath.patchbak" -Destination $gPath -Force -ErrorAction SilentlyContinue
Copy-Item -LiteralPath "$gsPath.patchbak" -Destination $gsPath -Force -ErrorAction SilentlyContinue

Hdr '9.7) ปิด BugTrap แล้วปล่อยให้ WER เก็บ dump (หาโมดูลที่ crash)'
$bt = Join-Path $srv 'BugTrap.dll'
$btOff = Join-Path $srv 'BugTrap.dll.off'
$btMoved = $false
if (Test-Path -LiteralPath $bt) { try { Move-Item -LiteralPath $bt -Destination $btOff -Force; $btMoved = $true; Info 'เปลี่ยนชื่อ BugTrap.dll -> BugTrap.dll.off' } catch { Log "  ย้ายไม่ได้: $($_.Exception.Message)" } }
Get-ChildItem 'C:\dumps' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
$okBT = TryField 'no-bugtrap' 75
Check $okBT 'Field ขึ้นได้เมื่อปิด BugTrap'
Get-ChildItem 'C:\dumps' -ErrorAction SilentlyContinue | ForEach-Object { Log ("  dump: " + $_.Name + "  " + [math]::Round($_.Length/1MB) + " MB") }
try {
    Get-WinEvent -LogName Application -MaxEvents 60 -ErrorAction Stop |
      Where-Object { $_.Id -in 1000, 1001, 1026 -and $_.Message -match 'SvrField|SvrAgent' } |
      Select-Object -First 4 | ForEach-Object { Log ("  [EVT " + $_.Id + "] " + (($_.Message -split "`r?`n") | Where-Object { $_ -match 'Faulting|Exception|module|code' } | Select-Object -First 5 | ForEach-Object { $_.Trim() }) -join ' | ') }
} catch { Log "  อ่าน Event Log ไม่ได้: $($_.Exception.Message)" }
if ($btMoved) { try { Move-Item -LiteralPath $btOff -Destination $bt -Force } catch { } }

Hdr '9.8) ทดลองตัด data\animation / effect / skinobject ออก (ชุดเดิมไม่มี 3 โฟลเดอร์นี้)'
$offDirs = @()
foreach ($d in 'animation', 'effect', 'skinobject') {
    $src = Join-Path $srv "data\$d"
    if (Test-Path -LiteralPath $src) {
        try { Move-Item -LiteralPath $src -Destination "$src.off" -Force; $offDirs += $src; Info "ย้าย data\$d ออกชั่วคราว" } catch { Log "  ย้าย $d ไม่ได้: $($_.Exception.Message)" }
    }
}
$okF = TryField 'no-fx' 240
Check $okF 'Field ขึ้นได้เมื่อไม่มี animation/effect/skinobject'
if ($okF) { Info '*** สรุป: Field ต้องการเฉพาะ glogic/level/glogicserver/map - ห้ามใส่ animation/effect/skinobject ***' }
foreach ($src in $offDirs) { try { Move-Item -LiteralPath "$src.off" -Destination $src -Force } catch { } }

Info 'พอร์ตที่ฟังอยู่ (service + control):'
(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
    Where-Object { $_.LocalPort -in 3000, 3004, 3003, 8123, 2001, 2003, 2008, 2002 } |
    Select-Object LocalAddress, LocalPort, OwningProcess | Sort-Object LocalPort | Format-Table | Out-String) | ForEach-Object { Log $_ }

Hdr '9.9) รายละเอียด crash ของ Field/Agent (dump + Report.wer)'
Get-ChildItem 'C:\dumps' -ErrorAction SilentlyContinue | ForEach-Object { Log ("  dump: " + $_.Name + "  " + [math]::Round($_.Length/1MB) + " MB") }
Get-ChildItem "$env:LOCALAPPDATA\CrashDumps" -ErrorAction SilentlyContinue | ForEach-Object { Log ("  localdump: " + $_.Name + "  " + [math]::Round($_.Length/1MB) + " MB") }
$rep = Get-ChildItem "$env:ProgramData\Microsoft\Windows\WER\ReportArchive" -Recurse -Filter 'Report.wer' -ErrorAction SilentlyContinue |
       Where-Object { (Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue) -match 'SvrField|SvrAgent' } | Select-Object -First 2
foreach ($r in $rep) {
    Log ("  --- " + $r.FullName)
    Get-Content $r.FullName -ErrorAction SilentlyContinue | Where-Object { $_ -match '^(Sig\[|AppName|AppPath|EventType|Response)' } | Select-Object -First 24 | ForEach-Object { Log ("    " + $_) }
}

Hdr '10) เชื่อมต่อ TCP เข้าพอร์ตจริง (แยก 127.0.0.1 + IP ในเครื่อง)'
foreach ($port in 8123, 3000, 3004, 3003) {
    $ok = $false
    try {
        $c = New-Object Net.Sockets.TcpClient
        $ar = $c.BeginConnect('127.0.0.1', $port, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(3000) -and $c.Connected) { $ok = $true }
        $c.Close()
    } catch { }
    Check $ok "เชื่อม 127.0.0.1:$port ได้"
}

Hdr '11) เก็บ log/ไฟล์ที่เซิร์ฟเวอร์เขียน'
New-Item -ItemType Directory -Force -Path "$out\logs" | Out-Null
Get-ChildItem -LiteralPath $srv -Recurse -Include *.log, *.txt, *.dmp, *.mdmp -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notlike '*\data\*' -and $_.FullName -notlike '*\Database\*' } |
    ForEach-Object { Log ('    ' + $_.FullName.Replace($srv, '') + "  $($_.Length) ไบต์"); Copy-Item -LiteralPath $_.FullName -Destination "$out\logs\" -ErrorAction SilentlyContinue }
Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like 'Svr*' } | ForEach-Object {
    Log ('    process: ' + $_.ProcessName + ' pid=' + $_.Id + " title='" + $_.MainWindowTitle + "'")
}
(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -in 3000, 3004, 3003, 8123, 2001, 2003, 2008, 2002 } |
    Select-Object LocalAddress, LocalPort, OwningProcess | Format-Table | Out-String) | ForEach-Object { Log $_ }
try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)
    $bmp.Save("$out\screenshot.png")
    Log '    บันทึก screenshot.png'
} catch { Log "    screenshot ไม่ได้: $($_.Exception.Message)" }
foreach ($k in $procs.Keys) { try { if (-not $procs[$k].HasExited) { Stop-Process -Id $procs[$k].Id -Force -ErrorAction SilentlyContinue } } catch { } }

Hdr '11.5) Windows Event Log + CrashDumps (หาสาเหตุที่ Field/Agent ไม่ขึ้น)'
foreach ($nm in 'SvrField', 'SvrAgent', 'SvrSession', 'SvrLogin') {
    try {
        $ev = Get-WinEvent -LogName Application -MaxEvents 400 -ErrorAction Stop |
              Where-Object { $_.Message -match $nm -and $_.LevelDisplayName -in 'Error', 'Warning' } |
              Select-Object -First 3
        foreach ($e in $ev) { Log ("    [" + $nm + "] " + $e.TimeCreated + " id=" + $e.Id + " :: " + (($e.Message -split "`n")[0..2] -join ' / ')) }
        if (-not $ev) { Info "$nm : ไม่มี error ใน Event Log" }
    } catch { Log "    อ่าน Event Log ไม่ได้: $($_.Exception.Message)" }
}
foreach ($d in "$env:LOCALAPPDATA\CrashDumps", "$env:ProgramData\Microsoft\Windows\WER\ReportArchive") {
    if (Test-Path $d) {
        Get-ChildItem $d -ErrorAction SilentlyContinue | Select-Object -First 5 | ForEach-Object { Log ("    dump: " + $_.FullName) }
    }
}

Hdr 'สรุป'
Log ("  PASS = $script:pass   FAIL = $script:fail")
$report | Out-File "$out\report.txt" -Encoding utf8
@{ pass = $script:pass; fail = $script:fail } | ConvertTo-Json | Out-File "$out\summary.json" -Encoding utf8
if ($script:fail -gt 0) { Write-Host "::error::มี $script:fail รายการไม่ผ่าน"; exit 1 }
Write-Host '::notice::ผ่านทุกข้อ'
exit 0
