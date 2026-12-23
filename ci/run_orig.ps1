# ============================================================================
#  โหมดรัน "ชุดเซิร์ฟเวอร์เดิม" (game-server.rar) — dot-source จาก server_test.ps1
#  ต้องมีตัวแปร: $orig (ที่แตกไฟล์), $out, $report, และฟังก์ชัน Log/Check/Info
# ============================================================================
Hdr '6.7) รันชุดเซิร์ฟเวอร์เดิมของผู้ขาย (ServerSession/Field/Agent/Login)'
$origSrv = Join-Path $orig 'game-server'
Check (Test-Path -LiteralPath $origSrv) 'มีโฟลเดอร์ game-server' $origSrv
if (-not (Test-Path -LiteralPath $origSrv)) { $report | Out-File (Join-Path $out 'report.txt') -Encoding utf8; exit 1 }

# --- 1) ก๊อปออกมาทำงาน (ไม่แตะต้นฉบับ) ---
$run = Join-Path $env:RUNNER_TEMP 'runsrv'
if (Test-Path -LiteralPath $run) { Remove-Item -LiteralPath $run -Recurse -Force -ErrorAction SilentlyContinue }
Copy-Item -LiteralPath $origSrv -Destination $run -Recurse -Force
Info "คัดลอกชุดเซิร์ฟเวอร์เดิมมาที่ $run"

# --- 2) แก้ cfg: IP -> 127.0.0.1, รหัส sa เดิม -> รหัสของเรา ---
$pw = $env:SA_PW
Get-ChildItem -LiteralPath (Join-Path $run 'cfg') -Filter '*.cfg' -ErrorAction SilentlyContinue | ForEach-Object {
    $txt = Get-Content -LiteralPath $_.FullName -Raw -Encoding Default
    $txt = $txt -replace '111\.111\.111\.111', '127.0.0.1'
    $txt = $txt -replace 'SSBNgx', $pw
    [System.IO.File]::WriteAllText($_.FullName, $txt, [System.Text.Encoding]::Default)
}
Log '    --- cfg หลังแก้ ---'
Get-ChildItem -LiteralPath (Join-Path $run 'cfg') -Filter '*.cfg' | ForEach-Object {
    Log ("    [" + $_.Name + "]")
    Get-Content -LiteralPath $_.FullName -Encoding Default | Where-Object { $_ -match '^\s*(server_ip|server_service_port|server_control_port|session_server|field_server|agent_server|.*odbc_name|.*odbc_pass)' } | ForEach-Object { Log ('      ' + $_.Trim()) }
}
Check (((Get-Content -LiteralPath (Join-Path $run 'cfg\[2].ServerField.cfg') -Raw) -match '127\.0\.0\.1')) 'cfg ถูกแก้เป็น 127.0.0.1 แล้ว'

# --- 3) เปิด 4 ตัวตามลำดับ + กดปุ่ม ---
$plan = @(
    @{ exe = '[1].ServerSession.exe'; name = 'Session(เดิม)'; port = 6000; bufs = @('Start') },
    @{ exe = '[2].ServerField.exe';   name = 'Field(เดิม)';   port = 6103; bufs = @('Connect Session', 'Start') },
    @{ exe = '[3].ServerAgent.exe';   name = 'Agent(เดิม)';   port = 6104; bufs = @('Connect Session', 'Connect Field', 'Start') },
    @{ exe = '[4].ServerLogin.exe';   name = 'Login(เดิม)';   port = 6161; bufs = @('Connect Session', 'Start') }
)
$procs = @{}
foreach ($s in $plan) {
    $exePath = Join-Path $run $s.exe
    if (-not (Test-Path -LiteralPath $exePath)) { Log "  [X] ไม่พบ $($s.exe)"; continue }
    try { $procs[$s.name] = Start-Process -FilePath $exePath -WorkingDirectory $run -PassThru } catch { Log "  เปิดไม่ได้: $($_.Exception.Message)"; continue }
    Info "เปิด $($s.name) (pid=$($procs[$s.name].Id))"
    Start-Sleep -Seconds 3
    foreach ($b in $s.bufs) { ClickBtn $procs[$s.name].Id $b $s.name $procs[$s.name]; Start-Sleep -Milliseconds 900 }
    $ok = $false
    for ($i = 0; $i -lt 150; $i++) {
        if (Get-NetTCPConnection -State Listen -LocalPort $s.port -ErrorAction SilentlyContinue) { $ok = $true; break }
        if ($i -gt 0 -and $i % 30 -eq 0) {
            $extra = ''
            try { $extra = " ram=$([math]::Round($procs[$s.name].WorkingSet64/1MB))MB responding=$($procs[$s.name].Responding)" } catch { }
            Log "      ... $($s.name) รอ $i วิ$extra"
        }
        Start-Sleep -Seconds 1
    }
    Check $ok "$($s.name) ฟังพอร์ต $($s.port)"
    if (-not $ok) { DumpWindows $procs[$s.name].Id $s.name $procs[$s.name] }
}

# --- 4) สรุปพอร์ต + ทดสอบ TCP ---
Hdr '6.8) พอร์ตของชุดเซิร์ฟเวอร์เดิม + TCP connect'
$listening = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Select-Object -ExpandProperty LocalPort -Unique
foreach ($pt in 6000, 6103, 6104, 6161, 8000, 8001, 8103, 8104) {
    if ($listening -contains $pt) { Log "    เปิด: $pt" }
}
foreach ($pt in 6000, 6103, 6104, 6161) {
    $okt = $false
    try { $c = New-Object Net.Sockets.TcpClient; $okt = $c.ConnectAsync('127.0.0.1', $pt).Wait(2500) -and $c.Connected; $c.Close() } catch { }
    Check $okt "ต่อ TCP 127.0.0.1:$pt ได้"
}
Shot 'orig-server'
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
