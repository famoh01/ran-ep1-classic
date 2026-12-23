# ============================================================================
#  CLIENT MODE v4: ใช้เฉพาะ 2 rar ในโฟลเดอร์ Drive เดียวกัน
#   - game-server.rar -> เปิด 4 เซิร์ฟเวอร์
#   - game-client.rar -> เปิดเกมด้วย "ตัวเข้าเกมหลัก.bat" + ถ่ายภาพ
# ============================================================================
function SqlExec([string]$db, [string]$q) {
    $cs = "Server=.\SQLEXPRESS;Database=$db;User Id=sa;Password=$($env:SA_PW);TrustServerCertificate=True;Encrypt=False"
    $cn = New-Object System.Data.SqlClient.SqlConnection $cs
    $cn.Open(); $cmd = $cn.CreateCommand(); $cmd.CommandText = $q; $cmd.CommandTimeout = 90
    $rd = $cmd.ExecuteReader(); $rows = @()
    while ($rd.Read()) { $v = @(); for ($i = 0; $i -lt $rd.FieldCount; $i++) { $v += [string]$rd.GetValue($i) }; $rows += ($v -join ' | ') }
    $rd.Close(); $cn.Close(); return $rows
}
$sevenZip = 'C:\ProgramData\Chocolatey\bin\7z.exe'
if (-not (Test-Path $sevenZip)) { $sevenZip = (Get-Command 7z -ErrorAction SilentlyContinue).Source }

Hdr 'C1) เปิดเซิร์ฟเวอร์ 4 ตัวจาก game-server.rar'
$origSrv = Join-Path $orig 'game-server'
& (Join-Path $PWD 'toolkit\_เครื่องมือ\patch_cfg.ps1') -ServerDir $origSrv -Ip '127.0.0.1' -Pw $env:SA_PW 2>&1 | ForEach-Object { Log ('    ' + $_) }
& (Join-Path $PWD 'toolkit\_เครื่องมือ\start_original.ps1') -ServerDir $origSrv -Ip '127.0.0.1' -WaitSession 45 -WaitField 240 -WaitAgent 150 -WaitLogin 90 2>&1 | ForEach-Object { Log ('    ' + $_) }
$upOk = $true; foreach ($pt in 6000, 6103, 6104, 6161) { if (-not (Get-NetTCPConnection -State Listen -LocalPort $pt -ErrorAction SilentlyContinue)) { $upOk = $false } }
Check $upOk 'เซิร์ฟเวอร์ 4 ตัวเปิดครบ'

Hdr 'C2) โครงสร้างตาราง UserInfo + account ที่มีอยู่'
try {
    foreach ($r in (SqlExec 'RanUser' "SELECT COLUMN_NAME+':'+DATA_TYPE+'('+ISNULL(CAST(CHARACTER_MAXIMUM_LENGTH AS varchar),'-')+')' FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='UserInfo' ORDER BY ORDINAL_POSITION")) { Log ('    ' + $r) }
    foreach ($r in (SqlExec 'RanUser' "SELECT TOP 8 CAST(UserNum AS varchar)+' '+UserName+' pass_len='+CAST(LEN(UserPass) AS varchar) FROM UserInfo")) { Log ('    มีแล้ว: ' + $r) }
} catch { Log ('    อ่านไม่ได้: ' + $_.Exception.Message) }

Hdr 'C3) สร้าง account (ปรับความยาวรหัสตามคอลัมน์)'
$acc = 'test01'; $pw2 = 'test1234'
$md5 = (Get-FileHash -InputStream ([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($pw2))) -Algorithm MD5).Hash.ToLower()
$plen = 32
try { $plen = [int](SqlExec 'RanUser' "SELECT ISNULL(CHARACTER_MAXIMUM_LENGTH,32) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='UserInfo' AND COLUMN_NAME='UserPass'")[0] } catch { }
Info "คอลัมน์ UserPass ยาว $plen -> เก็บรหัสแบบ $(if ($plen -ge 32) { 'MD5' } else { 'plain text' })"
$store = if ($plen -ge 32) { $md5 } else { $pw2 }
$made = $false
foreach ($q in @(
  "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'; INSERT INTO UserInfo (UserName,UserPass,UserAge) VALUES ('$acc','$store',30)",
  "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'; INSERT INTO UserInfo (UserName,UserPass) VALUES ('$acc','$store')"
)) { try { SqlExec 'RanUser' $q | Out-Null; $made = $true; break } catch { Log ('    ลองไม่ผ่าน: ' + $_.Exception.Message) } }
Check $made 'สร้าง account test01'
try { foreach ($r in (SqlExec 'RanUser' "SELECT UserName+' / '+UserPass FROM UserInfo")) { Log ('    ตรวจ: ' + $r) } } catch { }

Hdr 'C4) โหลด + แตก game-client.rar + ดูไฟล์ "ตัวเข้าเกมหลัก.bat"'
$clientRar = Join-Path $env:RUNNER_TEMP 'game-client.rar'
$clientDir = Join-Path $env:RUNNER_TEMP 'client'
$clientRoot = Join-Path $clientDir 'game-client'
if (-not (Test-Path -LiteralPath (Join-Path $clientRoot 'MiniA.exe'))) {
    if (-not (Test-Path $clientRar) -or (Get-Item $clientRar).Length -lt 100MB) {
        curl.exe -L --retry 2 --max-time 1500 -o $clientRar 'https://drive.usercontent.google.com/download?id=1SJTfh_yb0b1cEVItmh9CtlvUN5m6TrxM&export=download&confirm=t' 2>&1 | Select-Object -Last 1 | ForEach-Object { Log ('    ' + $_) }
    }
    New-Item -ItemType Directory -Path $clientDir -Force | Out-Null
    & $sevenZip x -p'S.M.CW.' -o"$clientDir" -y $clientRar 2>&1 | Select-Object -Last 2 | ForEach-Object { Log ('      ' + $_) }
}
Check (Test-Path -LiteralPath (Join-Path $clientRoot 'MiniA.exe')) 'แตก client สำเร็จ' $clientRoot
$bat = Join-Path $clientRoot 'ตัวเข้าเกมหลัก.bat'
if (Test-Path -LiteralPath $bat) {
    Log '    --- เนื้อหา ตัวเข้าเกมหลัก.bat ---'
    Get-Content -LiteralPath $bat -Encoding Default -ErrorAction SilentlyContinue | ForEach-Object { Log ('      | ' + $_) }
} else { Log '    ไม่พบ ตัวเข้าเกมหลัก.bat' }

Hdr 'C5) เปิดเกมด้วย ตัวเข้าเกมหลัก.bat'
if (Test-Path -LiteralPath $bat) {
    $b1 = Get-Process -Id $PID
    $cp = Start-Process -FilePath 'cmd.exe' -ArgumentList "/c `"$bat`"" -WorkingDirectory $clientRoot -PassThru -WindowStyle Minimized
    Info "สั่งรัน bat (cmd pid=$($cp.Id))"
    $shots = 0
    for ($i = 1; $i -le 12; $i++) {
        Start-Sleep -Seconds 6
        $game = Get-Process -Name 'MiniA' -ErrorAction SilentlyContinue | Select-Object -First 1
        $info = if ($game) { "MiniA ram=$([math]::Round($game.WorkingSet64/1MB))MB resp=$($game.Responding) title='$($game.MainWindowTitle)'" } else { 'MiniA ยังไม่ขึ้น' }
        Info ("วินาทีที่ " + ($i * 6) + ": " + $info)
        Shot ("game-" + ($i * 6))
        if ($game -and $i % 3 -eq 0 -and $W32ok) { try { [W32]::ForPid([uint32]$game.Id) | Select-Object -First 20 | ForEach-Object { Log ('    [game] ' + $_) } } catch { } }
        $shots++
    }
} else { Log '    ข้าม: ไม่มี bat' }
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
