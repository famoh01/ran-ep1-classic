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

Hdr '6.5) ดาวน์โหลด game-server.rar (3 GB) จาก Drive + แตก data ของเดิมมาใส่'
$rarUrl = 'https://drive.usercontent.google.com/download?id=1VbA2du-C5WOwoBos62AQd70_-Rr_gdQq&export=download&confirm=t'
$rar = Join-Path $env:RUNNER_TEMP 'game-server.rar'
Copy-Item -LiteralPath (Join-Path $srv 'data\glogic\glogic.rcc') -Destination (Join-Path $env:RUNNER_TEMP 'glogic_patch.rcc') -Force
$sz = 0; try { $sz = (Get-Item -LiteralPath $rar).Length } catch { }
if ($sz -gt 3000000000) {
    Info ("มีไฟล์ในแคชแล้ว " + [math]::Round($sz/1MB) + " MB - ข้ามการดาวน์โหลด")
} else {
    $urls = @(
        'https://drive.usercontent.google.com/download?id=1VbA2du-C5WOwoBos62AQd70_-Rr_gdQq&export=download&confirm=t',
        'https://drive.google.com/uc?export=download&id=1VbA2du-C5WOwoBos62AQd70_-Rr_gdQq&confirm=t',
        'https://drive.usercontent.google.com/download?id=1VbA2du-C5WOwoBos62AQd70_-Rr_gdQq&export=download&confirm=t'
    )
    $t0 = Get-Date
    foreach ($u in $urls) {
        Info "ดาวน์โหลด 3 GB (2-6 นาที): $u"
        & curl.exe -L --retry 4 --retry-delay 8 --retry-all-errors --max-time 1800 -A 'Mozilla/5.0' -o $rar $u 2>&1 | Select-Object -Last 1 | ForEach-Object { Log ('    ' + $_) }
        $sz = 0; try { $sz = (Get-Item -LiteralPath $rar).Length } catch { }
        if ($sz -gt 3000000000) { break }
        Log ("    ได้ " + [math]::Round($sz/1MB) + " MB - ลอง URL ถัดไป")
        Start-Sleep -Seconds 20
    }
}
$sz = 0; try { $sz = (Get-Item -LiteralPath $rar).Length } catch { }
Check ($sz -gt 3000000000) 'ดาวน์โหลด game-server.rar ครบ 3 GB' ("$([math]::Round($sz/1MB)) MB ใน $([int]((Get-Date)-$t0).TotalSeconds) วิ")
$sevenZip = (Get-Command 7z.exe -ErrorAction SilentlyContinue).Source
if (-not $sevenZip) { $sevenZip = 'C:\Program Files\7-Zip\7z.exe' }
Check (Test-Path -LiteralPath $sevenZip) 'มี 7-Zip บน runner' $sevenZip
Log '    --- โครงสร้างไฟล์ใน rar (40 บรรทัดแรก) ---'
& $sevenZip l "-pS.M.CW." $rar 2>&1 | Select-Object -First 40 | ForEach-Object { Log ('    ' + $_) }
$orig = Join-Path $env:RUNNER_TEMP 'orig'
Info 'แตกไฟล์ด้วยรหัส S.M.CW.'
& $sevenZip x -y "-pS.M.CW." "-o$orig" $rar 2>&1 | Select-Object -Last 4 | ForEach-Object { Log ('    ' + $_) }
$gl = Get-ChildItem -LiteralPath $orig -Recurse -Filter 'glogic.rcc' -ErrorAction SilentlyContinue | Select-Object -First 1
Check ($null -ne $gl) 'แตกไฟล์ได้ และเจอ glogic.rcc' $(if ($gl) { $gl.FullName } else { '' })
if ($gl) {
    $dataSrc = Split-Path -Parent $gl.DirectoryName
    Info "data ต้นทาง: $dataSrc"
    Get-ChildItem -LiteralPath $dataSrc -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        $mb = [math]::Round(((Get-ChildItem -LiteralPath $_.FullName -File -Recurse -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1MB, 1)
        Log ("    data\" + $_.Name + "  = $mb MB")
    }
    Log '    --- ไฟล์ใน data\glogic ของชุดเดิม ---'
    Get-ChildItem -LiteralPath (Join-Path $dataSrc 'glogic') -File -ErrorAction SilentlyContinue | Select-Object -First 12 | ForEach-Object { Log ("      " + $_.Name + "  " + [math]::Round($_.Length/1KB) + " KB") }
    Log '    --- ไฟล์ใน data\skinobject ของชุดเดิม ---'
    Get-ChildItem -LiteralPath (Join-Path $dataSrc 'skinobject') -ErrorAction SilentlyContinue | Select-Object -First 12 | ForEach-Object { Log ("      " + $_.Name) }
    if (Test-Path (Join-Path $PWD 'ci\CLIENT_MODE')) {
        . (Join-Path $PWD 'ci\run_client.ps1')
        exit 0
    }
    if (Test-Path (Join-Path $PWD 'ci\TOOLKIT_MODE')) {
        Hdr '6.9) ทดสอบ "ชุดตัวช่วย" ที่จะส่งมอบ (patch_cfg.ps1 + start_original.ps1)'
        $gs2 = Join-Path $orig 'game-server'
        Info '6.9.1 เขียน IP/รหัสลง cfg ด้วย patch_cfg.ps1'
        & (Join-Path $PWD 'toolkit\_เครื่องมือ\patch_cfg.ps1') -ServerDir $gs2 -Ip '127.0.0.1' -Pw $env:SA_PW 2>&1 | ForEach-Object { Log ('    ' + $_) }
        Check ((Get-Content -LiteralPath (Join-Path $gs2 'cfg\[2].ServerField.cfg') -Raw) -match '127\.0\.0\.1') 'patch_cfg.ps1 เขียน IP ลง cfg ได้'
        Info '6.9.2 เปิดเซิร์ฟเวอร์ด้วย start_original.ps1'
        & (Join-Path $PWD 'toolkit\_เครื่องมือ\start_original.ps1') -ServerDir $gs2 -Ip '127.0.0.1' -WaitSession 45 -WaitField 240 -WaitAgent 150 -WaitLogin 90 2>&1 | ForEach-Object { Log ('    ' + $_) }
        $rc2 = $LASTEXITCODE
        Check ($rc2 -eq 0) 'start_original.ps1 คืนค่า 0 (ครบ 4 ตัว)' ("rc=$rc2")
        foreach ($pt2 in 6000, 6103, 6104, 6161) {
            $okl = [bool](Get-NetTCPConnection -State Listen -LocalPort $pt2 -ErrorAction SilentlyContinue)
            Check $okl "พอร์ต $pt2 เปิด (จากชุดตัวช่วย)"
        }
        Shot 'toolkit-run'
        $report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
        exit 0
    }
    if (Test-Path (Join-Path $PWD 'ci\ORIG_MODE')) {
        Info 'โหมด ORIG: ข้ามการคัดลอก data - จะรันชุดเซิร์ฟเวอร์เดิมทั้งชุด'
        . (Join-Path $PWD 'ci\run_orig.ps1')
        exit 0
    }
    $oldData = Join-Path $srv 'data_ของเราเดิม'
    if (Test-Path -LiteralPath $oldData) { Remove-Item -LiteralPath $oldData -Recurse -Force -ErrorAction SilentlyContinue }
    try { Move-Item -LiteralPath (Join-Path $srv 'data') -Destination $oldData -Force } catch { Log "  ย้าย data เดิมไม่ได้: $($_.Exception.Message)" }
    New-Item -ItemType Directory -Path (Join-Path $srv 'data') -Force -ErrorAction SilentlyContinue | Out-Null
    Copy-Item -Path (Join-Path $dataSrc '*') -Destination (Join-Path $srv 'data') -Recurse -Force -ErrorAction SilentlyContinue
    Check (TP "$srv\data\glogic\glogic.rcc") 'คัดลอก data ของชุดเดิมแล้ว'
    Check (TP "$srv\data\skinobject\skinobject.rcc") 'ได้ data\skinobject\skinobject.rcc (ตัวที่ขาด)'
    # เติมไฟล์ที่ชุดเดิมไม่มี ให้ FieldServer ครบตามที่มันขอ
    $fill = @(
        @{ f = 'glogic\level.rcc';               s = 'glogic\level.rcc' },
        @{ f = 'glogicserver\glogicserver.rcc';  s = 'glogicserver\glogicserver.rcc' },
        @{ f = 'map\map.rcc';                    s = 'map\map.rcc' }
    )
    foreach ($x in $fill) {
        $dst = Join-Path $srv ("data\" + $x.f)
        if (-not (Test-Path -LiteralPath $dst)) {
            $srcF = Join-Path $oldData $x.s
            if (Test-Path -LiteralPath $srcF) {
                New-Item -ItemType Directory -Path (Split-Path $dst -Parent) -Force -ErrorAction SilentlyContinue | Out-Null
                Copy-Item -LiteralPath $srcF -Destination $dst -Force -ErrorAction SilentlyContinue
                Info ("เติมไฟล์ที่ชุดเดิมไม่มี: " + $x.f)
            } else { Log ("  ไม่มีต้นฉบับให้เติม: " + $x.f) }
        }
    }
    Log '    --- สรุป data ที่ใช้ทดสอบ ---'
    foreach ($d in 'glogic', 'glogicserver', 'map', 'skinobject', 'skin', 'skeleton', 'piece') {
        $p0 = Join-Path $srv ("data\" + $d)
        if (Test-Path -LiteralPath $p0) {
            $cnt = (Get-ChildItem -LiteralPath $p0 -Recurse -File -ErrorAction SilentlyContinue | Measure-Object).Count
            Log ("      data\" + $d + " : $cnt ไฟล์")
        } else { Log ("      data\" + $d + " : ไม่มี") }
    }
}

if (Test-Path (Join-Path $PWD 'ci\LIST_ONLY')) {
    Hdr '6.6) [โหมดสำรวจ] ดูโครงสร้างชุดเซิร์ฟเวอร์เดิม'
    $gs = Join-Path $orig 'game-server'
    Log '  --- ไฟล์ที่ root ของ game-server ---'
    Get-ChildItem -LiteralPath $gs -File -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object { Log ("    " + $_.Name + "  " + [math]::Round($_.Length/1KB) + " KB") }
    Log '  --- โฟลเดอร์ที่ root ---'
    Get-ChildItem -LiteralPath $gs -Directory -ErrorAction SilentlyContinue | ForEach-Object { Log ("    " + $_.Name) }
    Log '  --- cfg ---'
    Get-ChildItem -LiteralPath (Join-Path $gs 'cfg') -File -ErrorAction SilentlyContinue | ForEach-Object { Log ("    " + $_.Name + "  " + $_.Length + " B") }
    Log '  --- เนื้อหา cfg ทุกไฟล์ ---'
    Get-ChildItem -LiteralPath (Join-Path $gs 'cfg') -File -Filter '*.cfg' -ErrorAction SilentlyContinue | ForEach-Object {
        Log ("  === " + $_.Name + " ===")
        Get-Content -LiteralPath $_.FullName -ErrorAction SilentlyContinue | Select-Object -First 45 | ForEach-Object { Log ("    " + $_) }
    }
    Log '  --- exe ทั้งหมด ---'
    Get-ChildItem -LiteralPath $gs -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue | Select-Object -First 25 | ForEach-Object { Log ("    " + $_.FullName.Replace($gs, '') + "  " + [math]::Round($_.Length/1KB) + " KB") }
    Log '  --- ไฟล์ .ini/.txt ที่ root หรือ cfg ---'
    Get-ChildItem -LiteralPath $gs -Recurse -Include '*.ini', '*.txt' -ErrorAction SilentlyContinue | Select-Object -First 30 | ForEach-Object { Log ("    " + $_.FullName.Replace($gs, '')) }
    Log '  --- db folder ---'
    Get-ChildItem -LiteralPath (Join-Path $gs 'db') -ErrorAction SilentlyContinue | Select-Object -First 20 | ForEach-Object { Log ("    " + $_.Name + "  " + [math]::Round($_.Length/1MB) + " MB") }
    $report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
    exit 0
}

Hdr '7) ตรวจ data ที่ FieldServer บังคับใช้ (ไม่ต้องโหลด client 1.7 GB แล้ว)'
foreach ($f in 'data\glogic\glogic.rcc', 'data\glogic\level.rcc', 'data\glogicserver\glogicserver.rcc', 'data\map\map.rcc') {
    Check (TP (Join-Path $srv $f)) "มี $f"
}
$skinOk = TP "$srv\data\skinobject\skinobject.rcc"
Info ("data\skinobject\skinobject.rcc : " + $(if ($skinOk) { 'มี (ชุดผู้ใช้ต้องนำเข้าจาก game-server.rar)' } else { 'ไม่มี - Field จะขึ้น Skin File Load Fail (คาดไว้)' }))
if ($clientAsset) { Info ("client บน release มีอยู่จริง: " + [math]::Round($clientAsset.size/1MB) + " MB (ไม่ได้ดาวน์โหลดในเทสต์นี้)") }

Hdr '8) เขียน IP/รหัสลง cfg ด้วยสคริปต์ของชุดจริง'
& "$srv\_เครื่องมือ\apply_cfg.ps1" -Ip '127.0.0.1' -Pw $env:SA_PW
$cfgTxt = Get-Content -LiteralPath "$srv\cfg\[3]SvrAgent.ini" -Encoding Default
$cfgTxt | Where-Object { $_ -match '^(server_ip|session_server|field_server|user_odbc_pass)' } | ForEach-Object { Log ('    ' + $_.Trim()) }
Check (($cfgTxt -join "`n") -notmatch 'YOUR_SERVER_IP|YOUR_DB_PASSWORD') 'cfg ไม่เหลือค่า placeholder แล้ว'
Check (($cfgTxt -join "`n") -match 'field_server 0 0 RanEP1_Field\s+127\.0\.0\.1\s+3004') 'field_server ยังมีพอร์ต 3004 ครบ'

Hdr '9) เปิดเซิร์ฟเวอร์ 4 ตัว ด้วยสคริปต์จริงของชุดส่งมอบ (_เครื่องมือ\start_servers.ps1)'
$ssPath = Join-Path $srv '_เครื่องมือ\start_servers.ps1'
if (-not (Test-Path -LiteralPath $ssPath)) {
    $hit = Get-ChildItem -LiteralPath $srv -Recurse -Filter 'start_servers.ps1' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($hit) { $ssPath = $hit.FullName; Info "เจอสคริปต์ที่: $($hit.FullName)" }
}
Check (Test-Path -LiteralPath $ssPath) 'มี start_servers.ps1 ในชุด' $ssPath
$ssLog = Join-Path $out 'start_servers.txt'
try {
    $ssOut = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ssPath -Ip 127.0.0.1 -WaitField 240 -WaitAgent 150 -WaitLogin 90 2>&1
    $ssCode = $LASTEXITCODE
} catch { $ssOut = @("รันสคริปต์ไม่สำเร็จ: $($_.Exception.Message)"); $ssCode = -1 }
$ssOut | ForEach-Object { Log ("    " + $_) }
try { ($ssOut -join "`r`n") | Out-File $ssLog -Encoding utf8 } catch { }
Log "    (exit code = $ssCode)"
foreach ($pp in 3000, 3004, 3003, 8123) {
    $l = [bool](Get-NetTCPConnection -State Listen -LocalPort $pp -ErrorAction SilentlyContinue)
    Check $l "พอร์ต $pp เปิด (จาก start_servers.ps1)"
}
$ssUp = @(3000, 3004, 3003, 8123 | Where-Object { Get-NetTCPConnection -State Listen -LocalPort $_ -ErrorAction SilentlyContinue }).Count
Info "สคริปต์ชุดส่งมอบเปิดได้ $ssUp/4 ตัว (exit=$ssCode)"
if (Test-Path -LiteralPath (Join-Path $srv '_บันทึก_เปิดเซิร์ฟเวอร์.txt')) {
    Get-Content (Join-Path $srv '_บันทึก_เปิดเซิร์ฟเวอร์.txt') | Select-Object -Last 22 | ForEach-Object { Log ("    [log] " + $_) }
}
Get-ChildItem (Join-Path $srv 'data') -Directory -ErrorAction SilentlyContinue | ForEach-Object { Log ("    data\: " + $_.Name) }

Hdr '9.7) ดึงหน้าต่าง Field/Agent ขึ้นมาถ่ายภาพ + อ่านข้อความ (ดูว่าติดอะไร)'
$focusPs = Join-Path $PWD 'ci\focus_win.ps1'
foreach ($nm in 'SvrField', 'SvrAgent') {
    $pp2 = Get-Process -Name "*$nm*" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $pp2) { Info "$nm : ไม่มีโปรเซส (ปิดไปแล้ว)"; continue }
    try {
        $psi = New-Object Diagnostics.ProcessStartInfo
        $psi.FileName = 'powershell.exe'
        $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$focusPs`" -Name $nm"
        $psi.RedirectStandardOutput = $true; $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $pr2 = [Diagnostics.Process]::Start($psi)
        if ($pr2.WaitForExit(15000)) { Log ("    [" + $nm + "] " + ($pr2.StandardOutput.ReadToEnd()).Trim()) } else { try { $pr2.Kill() } catch { }; Log "    [$nm] focus หมดเวลา" }
    } catch { Log "    focus ไม่ได้: $($_.Exception.Message)" }
    Start-Sleep -Milliseconds 800
    Shot ("win-" + $nm)
    if ($W32ok) { try { [W32]::ForPid([uint32]$pp2.Id) | Select-Object -First 15 | ForEach-Object { Log ("    [" + $nm + "] " + $_) } } catch { } }
}

Hdr '9.5) ทดสอบซ้ำด้วย glogic.rcc ที่แพตช์ EP1 (cap 197 / 64 แมพ)'
$upNow = @(3000, 3004, 3003, 8123 | Where-Object { Get-NetTCPConnection -State Listen -LocalPort $_ -ErrorAction SilentlyContinue }).Count
Info "สถานะก่อนทดสอบซ้ำ: $upNow/4 ตัว"
if ($upNow -ge 3) {
    Get-Process -Name '*Svr*' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
    $patched = Join-Path $env:RUNNER_TEMP 'glogic_patch.rcc'
    if (Test-Path -LiteralPath $patched) {
        Copy-Item -LiteralPath $patched -Destination (Join-Path $srv 'data\glogic\glogic.rcc') -Force
        Info 'ใส่ glogic.rcc ที่แพตช์ EP1 ทับแล้ว - เปิดเซิร์ฟเวอร์ใหม่'
        $ssOut2 = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ssPath -Ip 127.0.0.1 -WaitField 200 -WaitAgent 120 -WaitLogin 90 2>&1
        $ssOut2 | ForEach-Object { Log ('    ' + $_) }
        $up2 = @(3000, 3004, 3003, 8123 | Where-Object { Get-NetTCPConnection -State Listen -LocalPort $_ -ErrorAction SilentlyContinue }).Count
        Check ($up2 -ge 3) "เซิร์ฟเวอร์ขึ้นด้วย glogic ที่แพตช์ EP1 ($up2/4)"
    } else { Info 'ไม่พบไฟล์ glogic ที่แพตช์ - ข้ามการทดสอบนี้' }
} else { Info 'ยังไม่ครบ 3 ตัว - ข้ามการทดสอบซ้ำ' }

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
