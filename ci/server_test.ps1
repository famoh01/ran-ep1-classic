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

$hdr  = @{ Authorization = "Bearer $env:GH_TOKEN"; Accept = 'application/vnd.github+json' }
$dl   = @{ Authorization = "Bearer $env:GH_TOKEN"; Accept = 'application/octet-stream' }
$repo = $env:GITHUB_REPOSITORY
$S    = '.\SQLEXPRESS'

Hdr '1) ดาวน์โหลดชุดเซิร์ฟเวอร์จาก release'
try {
    $rels = Invoke-RestMethod -Headers $hdr "https://api.github.com/repos/$repo/releases"
} catch { Log "  อ่าน release ไม่ได้: $($_.Exception.Message)"; $rels = @() }
$asset = $null; $clientAsset = $null
foreach ($r in $rels) { foreach ($a in $r.assets) {
    if ($a.name -eq 'EP1-Server-oneclick.zip') { $asset = $a }
    if ($a.name -eq 'Ran-Online-EP1.zip')      { $clientAsset = $a }
} }
Check ($null -ne $asset) 'พบ asset EP1-Server-oneclick.zip' ($(if ($asset) { "$($asset.size) ไบต์" } else { '' }))
if (-not $asset) { Log '  ยกเลิก: ไม่มีไฟล์ชุดเซิร์ฟเวอร์'; $report | Out-File "$out\report.txt" -Encoding utf8; exit 1 }

$zip = Join-Path $env:RUNNER_TEMP 'srv.zip'
Invoke-WebRequest -Uri $asset.url -Headers $dl -OutFile $zip
$srv = Join-Path $env:RUNNER_TEMP 'srv'
Expand-Archive -Path $zip -DestinationPath $srv -Force
Check (Test-Path "$srv\RUN_EP1.bat") 'แตก zip ได้ มี RUN_EP1.bat'
foreach ($f in '[1]SvrSession.exe', '[2]SvrField.exe', '[3]SvrAgent.exe', '[4]SvrLogin.exe') {
    Check (Test-Path (Join-Path $srv $f)) "มี $f"
}
foreach ($d in 'mfc71.dll', 'msvcp71.dll', 'msvcr71.dll', 'd3dx9_26.dll', 'tbb.dll', 'dbghelp.dll', 'BugTrap.dll') {
    Check (Test-Path (Join-Path $srv $d)) "มี DLL $d"
}

Hdr '2) รัน TEST_ตรวจระบบ.bat ของจริง'
$tb = & cmd.exe /c "echo. | `"$srv\_เครื่องมือ\TEST_ตรวจระบบ.bat`"" 2>&1
($tb | Out-String) | Out-File "$out\test-ตรวจระบบ.txt" -Encoding utf8
$tb | ForEach-Object { Log ('    ' + $_) }

Hdr '3) ตรวจ d3dxof.dll (ของ DirectX 9)'
$dxofSys = Test-Path (Join-Path $env:WINDIR 'System32\d3dxof.dll')
$dxofLoc = Test-Path (Join-Path $srv 'd3dxof.dll')
Log "  System32\d3dxof.dll = $dxofSys ; ในชุด = $dxofLoc"
if (-not ($dxofSys -or $dxofLoc)) {
    Log '  ยังไม่มี -> ลองติดตั้ง DirectX End-User Runtime ผ่าน choco'
    & choco install directx -y --no-progress --limit-output 2>&1 | Tee-Object -FilePath "$out\choco-directx.log" | Select-Object -Last 8 | ForEach-Object { Log ('    ' + $_) }
    $dxofSys = Test-Path (Join-Path $env:WINDIR 'System32\d3dxof.dll')
    Log "  หลังติดตั้ง: System32\d3dxof.dll = $dxofSys"
}
Check ($dxofSys -or $dxofLoc) 'มี d3dxof.dll ให้ SvrField/SvrAgent เรียกใช้' 'ถ้าไม่มี 2 ตัวนี้จะเปิดไม่ขึ้น'

Hdr '4) SQL Server'
$svc = Get-Service -Name 'MSSQL*' -ErrorAction SilentlyContinue
if (-not $svc) {
    Log '  ไม่พบ SQL Server -> ติดตั้ง sql-server-express (10-15 นาที)'
    & choco install sql-server-express -y --no-progress --limit-output 2>&1 | Tee-Object -FilePath "$out\choco-sql.log" | Select-Object -Last 10 | ForEach-Object { Log ('    ' + $_) }
    Start-Sleep -Seconds 20
    $svc = Get-Service -Name 'MSSQL*' -ErrorAction SilentlyContinue
}
Check ($null -ne $svc) 'มี service SQL Server' (($svc | ForEach-Object { $_.Name + '=' + $_.Status }) -join ', ')
if ($svc) { $svc | ForEach-Object { if ($_.Status -ne 'Running') { Start-Service $_.Name -ErrorAction SilentlyContinue } } }

# เปิด mixed mode + ตั้งรหัส sa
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
    Start-Sleep -Seconds 12
    Log "  instance = $instName (mixed mode เปิดแล้ว)"
}
$sqlcmd = (Get-ChildItem 'C:\Program Files\Microsoft SQL Server' -Recurse -Filter sqlcmd.exe -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
if (-not $sqlcmd) { $sqlcmd = 'sqlcmd' }
Log "  sqlcmd = $sqlcmd"
if ($instName -and $instName -ne 'SQLEXPRESS') { $S = ".\$instName" }

$r = & $sqlcmd -S $S -E -b -Q "ALTER LOGIN sa WITH PASSWORD=N'$($env:SA_PW)'; ALTER LOGIN sa ENABLE;" 2>&1
Log ("  ตั้งรหัส sa: " + ($r -join ' '))

Hdr '5) Restore ฐานข้อมูล 4 ตัว'
foreach ($db in 'RanUser', 'RanGame1', 'RanLog', 'RanShop') {
    $bak = Join-Path $srv "Database\$db.bak"
    $q = "RESTORE DATABASE [$db] FROM DISK=N'$bak' WITH REPLACE, RECOVERY"
    $r = & $sqlcmd -S $S -E -b -Q $q 2>&1
    Check ($LASTEXITCODE -eq 0) "restore $db" (($r | Select-Object -First 1) -join ' ')
}
$r = & $sqlcmd -S $S -U sa -P $env:SA_PW -d RanUser -b -Q "SELECT COUNT(*) AS n FROM sys.tables" 2>&1
Check ($LASTEXITCODE -eq 0) 'ล็อกอินด้วย sa + อ่านตารางใน RanUser ได้' (($r | Select-Object -Last 2) -join ' ')

Hdr '6) สร้าง ODBC DSN 32-bit (RanUser / RanLog)'
foreach ($n in 'RanUser', 'RanLog') {
    $has = $null
    try { $has = Get-OdbcDsn -Name $n -DsnType System -Platform '32-bit' -ErrorAction Stop } catch { }
    if (-not $has) {
        try {
            Add-OdbcDsn -Name $n -DriverName 'SQL Server' -DsnType System -Platform '32-bit' -SetPropertyValue @("Server=$S", "Database=$n") -ErrorAction Stop
        } catch { Log "  สร้าง DSN $n ไม่ได้: $($_.Exception.Message)" }
    }
    $has = $null
    try { $has = Get-OdbcDsn -Name $n -DsnType System -Platform '32-bit' -ErrorAction Stop } catch { }
    Check ($null -ne $has) "มี DSN $n (32-bit)"
}

Hdr '7) เตรียม data\map จาก client (1.4 GB)'
$mapOk = Test-Path "$srv\data\map\w_city_01.wld"
if (-not $mapOk -and $clientAsset) {
    Log "  ดาวน์โหลด client $(  [math]::Round($clientAsset.size/1MB) ) MB ..."
    $cz = Join-Path $env:RUNNER_TEMP 'client.zip'
    try {
        Invoke-WebRequest -Uri $clientAsset.url -Headers $dl -OutFile $cz
        $sevenZip = (Get-Command 7z.exe -ErrorAction SilentlyContinue).Source
        if (-not $sevenZip) { $sevenZip = 'C:\Program Files\7-Zip\7z.exe' }
        & $sevenZip x -y "-o$srv" $cz 'data\map\*' 2>&1 | Select-Object -Last 3 | ForEach-Object { Log ('    ' + $_) }
    } catch { Log "  ดาวน์โหลด/แตก client ไม่ได้: $($_.Exception.Message)" }
    $mapOk = Test-Path "$srv\data\map\w_city_01.wld"
}
Check $mapOk 'มี data\map (ไฟล์ .wld) ให้ FieldServer'

Hdr '8) เขียนค่า IP/รหัสลง cfg ด้วยสคริปต์จริงของชุด'
& "$srv\_เครื่องมือ\apply_cfg.ps1" -Ip '127.0.0.1' -Pw $env:SA_PW
Get-Content "$srv\cfg\[3]SvrAgent.ini" | Where-Object { $_ -match '^(server_ip|session_server|field_server|user_odbc_pass)' } | ForEach-Object { Log ('    ' + $_.Trim()) }

Hdr '9) เปิดเซิร์ฟเวอร์ 4 ตัวจริง + เช็คพอร์ต'
$servers = @(
    @{ exe = '[1]SvrSession.exe'; name = 'Session'; port = 3000 },
    @{ exe = '[2]SvrField.exe';   name = 'Field';   port = 3004 },
    @{ exe = '[3]SvrAgent.exe';   name = 'Agent';   port = 3003 },
    @{ exe = '[4]SvrLogin.exe';   name = 'Login';   port = 8123 }
)
$procs = @{}
foreach ($s in $servers) {
    $exePath = Join-Path $srv $s.exe
    $before = (Get-ChildItem $srv -Recurse -Include *.log, *.txt -ErrorAction SilentlyContinue | Measure-Object).Count
    try { $p = Start-Process -FilePath $exePath -WorkingDirectory $srv -PassThru } catch { Log "  start $($s.name) ไม่ได้: $($_.Exception.Message)"; continue }
    $procs[$s.name] = $p
    Start-Sleep -Seconds 5
    $p.Refresh()
    $listen = $false
    for ($i = 0; $i -lt 25; $i++) {
        if (Get-NetTCPConnection -State Listen -LocalPort $s.port -ErrorAction SilentlyContinue) { $listen = $true; break }
        Start-Sleep -Seconds 1
        $p.Refresh()
        if ($p.HasExited) { break }
    }
    $title = ''
    try { $p.Refresh(); $title = $p.MainWindowTitle } catch { }
    $detail = "alive=$(-not $p.HasExited)"
    if ($p.HasExited) { $detail += " exitcode=$($p.ExitCode)" }
    if ($title) { $detail += " window='$title'" }
    Check $listen "$($s.name) ($($s.exe)) ฟังพอร์ต $($s.port)" $detail
}

Hdr '10) ทดสอบเชื่อมต่อ TCP เข้าพอร์ตจริง'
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
Get-ChildItem $srv -Recurse -Include *.log, *.txt, *.mdmp, *.dmp -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notlike '*\data\*' } |
    ForEach-Object { Log ('    ' + $_.FullName.Replace($srv, '') + "  $($_.Length) ไบต์"); Copy-Item $_.FullName "$out\logs\" -ErrorAction SilentlyContinue }
Get-Process | Where-Object { $_.ProcessName -like 'Svr*' } | ForEach-Object { Log ('    process: ' + $_.ProcessName + ' pid=' + $_.Id + ' title=' + $_.MainWindowTitle) }
foreach ($k in $procs.Keys) { try { if (-not $procs[$k].HasExited) { Stop-Process -Id $procs[$k].Id -Force -ErrorAction SilentlyContinue } } catch { } }

Hdr 'สรุป'
Log ("  PASS = $script:pass   FAIL = $script:fail")
$report | Out-File "$out\report.txt" -Encoding utf8
@{ pass = $script:pass; fail = $script:fail } | ConvertTo-Json | Out-File "$out\summary.json" -Encoding utf8
if ($script:fail -gt 0) { Write-Host "::error::มี $script:fail รายการไม่ผ่าน"; exit 1 }
Write-Host '::notice::ผ่านทุกข้อ'
exit 0
