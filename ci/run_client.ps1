# ============================================================================
#  CLIENT MODE: ใช้เฉพาะไฟล์ในโฟลเดอร์ Drive "RanEp1"
#   - game-server.rar (แตกแล้วในขั้น 6.5) -> เปิด 4 เซิร์ฟเวอร์
#   - game-client.rar -> แตกแล้วเปิด client ถ่ายภาพ
# ============================================================================
function SqlExec([string]$db, [string]$q) {
    $cs = "Server=.\SQLEXPRESS;Database=$db;User Id=sa;Password=$($env:SA_PW);TrustServerCertificate=True;Encrypt=False"
    $cn = New-Object System.Data.SqlClient.SqlConnection $cs
    $cn.Open()
    $cmd = $cn.CreateCommand(); $cmd.CommandText = $q; $cmd.CommandTimeout = 90
    $rd = $cmd.ExecuteReader()
    $rows = @()
    while ($rd.Read()) { $vals = @(); for ($i = 0; $i -lt $rd.FieldCount; $i++) { $vals += [string]$rd.GetValue($i) }; $rows += ($vals -join ' ') }
    $rd.Close(); $cn.Close()
    return $rows
}

$sevenZip = 'C:\ProgramData\Chocolatey\bin\7z.exe'
if (-not (Test-Path $sevenZip)) { $sevenZip = (Get-Command 7z -ErrorAction SilentlyContinue).Source }

Hdr 'C1) เปิดเซิร์ฟเวอร์ 4 ตัวจาก game-server.rar'
$origSrv = Join-Path $orig 'game-server'
& (Join-Path $PWD 'toolkit\_เครื่องมือ\patch_cfg.ps1') -ServerDir $origSrv -Ip '127.0.0.1' -Pw $env:SA_PW 2>&1 | ForEach-Object { Log ('    ' + $_) }
& (Join-Path $PWD 'toolkit\_เครื่องมือ\start_original.ps1') -ServerDir $origSrv -Ip '127.0.0.1' -WaitSession 45 -WaitField 240 -WaitAgent 150 -WaitLogin 90 2>&1 | ForEach-Object { Log ('    ' + $_) }
$upOk = $true
foreach ($pt in 6000, 6103, 6104, 6161) { if (-not (Get-NetTCPConnection -State Listen -LocalPort $pt -ErrorAction SilentlyContinue)) { $upOk = $false } }
Check $upOk 'เซิร์ฟเวอร์ 4 ตัวเปิดครบ'

Hdr 'C2) สร้าง account ใน RanUser'
$acc = 'test01'; $pw2 = 'test1234'
$md5 = (Get-FileHash -InputStream ([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($pw2))) -Algorithm MD5).Hash.ToLower()
$md5gm = (Get-FileHash -InputStream ([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes('12345'))) -Algorithm MD5).Hash.ToLower()
Info "test01/$pw2 -> $md5"
$made = $false
foreach ($q in @(
  "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'; INSERT INTO UserInfo (UserNum,UserName,UserPass,UserAge) VALUES (9001,'$acc','$md5',30)",
  "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'; INSERT INTO UserInfo (UserName,UserPass,UserAge) VALUES ('$acc','$md5',30)",
  "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'; INSERT INTO UserInfo (UserName,UserPass) VALUES ('$acc','$md5')"
)) { try { SqlExec 'RanUser' $q | Out-Null; $made = $true; break } catch { Log ('    ลองไม่ผ่าน: ' + $_.Exception.Message) } }
Check $made 'สร้าง account test01'
try {
    SqlExec 'RanUser' "IF NOT EXISTS(SELECT 1 FROM UserInfo WHERE UserName='GmUser') INSERT INTO UserInfo (UserName,UserPass,UserAge) VALUES ('GmUser','$md5gm',30)" | Out-Null
    Log ('    มีในระบบ: ' + ((SqlExec 'RanUser' "SELECT TOP 10 UserName FROM UserInfo") -join ', '))
} catch { Log ('    เพิ่ม GmUser ไม่ได้: ' + $_.Exception.Message) }

Hdr 'C3) โหลด + แตก game-client.rar (3.09 GB)'
$clientRar = Join-Path $env:RUNNER_TEMP 'game-client.rar'
$clientDir = Join-Path $env:RUNNER_TEMP 'client'
$url = 'https://drive.usercontent.google.com/download?id=1SJTfh_yb0b1cEVItmh9CtlvUN5m6TrxM&export=download&confirm=t'
if (-not (Test-Path $clientRar) -or (Get-Item $clientRar).Length -lt 100MB) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    curl.exe -L --retry 2 --max-time 1500 -o $clientRar $url 2>&1 | Select-Object -Last 1 | ForEach-Object { Log ('    ' + $_) }
    $sw.Stop()
}
$sz = 0; try { $sz = (Get-Item $clientRar).Length } catch { }
Check ($sz -gt 100MB) 'ดาวน์โหลด game-client.rar' ("$([math]::Round($sz/1MB)) MB")
if ($sz -gt 100MB) {
    New-Item -ItemType Directory -Path $clientDir -Force | Out-Null
    & $sevenZip x -p'S.M.CW.' -o"$clientDir" -y $clientRar 2>&1 | Select-Object -Last 2 | ForEach-Object { Log ('      ' + $_) }
    $root = Get-ChildItem -LiteralPath $clientDir -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($root) { $clientRoot = $root.FullName } else { $clientRoot = $clientDir }
    Info "client อยู่ที่ $clientRoot"
    Get-ChildItem -LiteralPath $clientRoot -File -ErrorAction SilentlyContinue | Select-Object -First 25 | ForEach-Object { Log ('      ' + $_.Name + '  ' + [math]::Round($_.Length/1KB) + ' KB') }
    Log '    --- exe ทั้งหมดใน client ---'
    Get-ChildItem -LiteralPath $clientRoot -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue | Select-Object -First 20 | ForEach-Object { Log ('      EXE: ' + $_.FullName.Replace($clientRoot, '') + '  ' + [math]::Round($_.Length/1KB) + ' KB') }
    Log '    --- ini ที่ root ---'
    Get-ChildItem -LiteralPath $clientRoot -Filter '*.ini' -ErrorAction SilentlyContinue | ForEach-Object { Log ('      INI: ' + $_.Name + ' ' + $_.Length + ' B') }

    Hdr 'C4) เปิด client + ถ่ายภาพ'
    $cand = Get-ChildItem -LiteralPath $clientRoot -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '(?i)launch|start|play|MiniA' } | Select-Object -First 1
    if (-not $cand) { $cand = Get-ChildItem -LiteralPath $clientRoot -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1 }
    if ($cand) {
        Info ("จะเปิด: " + $cand.FullName)
        $cp = Start-Process -FilePath $cand.FullName -WorkingDirectory $cand.DirectoryName -PassThru
        foreach ($w in 8, 8, 10, 12, 15, 15) {
            Start-Sleep -Seconds $w
            try { $cp.Refresh(); Info ("ram=" + [math]::Round($cp.WorkingSet64/1MB) + "MB responding=" + $cp.Responding + " title='" + $cp.MainWindowTitle + "'") } catch { Info 'ปิดไปแล้ว' }
            Shot ("client-" + $w)
            if ($W32ok) { try { [W32]::ForPid([uint32]$cp.Id) | Select-Object -First 25 | ForEach-Object { Log ('    [client] ' + $_) } } catch { } }
        }
    } else { Log '    ไม่พบ exe ใน client' }
}
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
