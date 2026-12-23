# ============================================================================
#  โหมดลองเปิด client (MiniA.exe) + สร้าง account + ถ่ายภาพหน้าจอ
# ============================================================================
Hdr 'C1) เตรียมเซิร์ฟเวอร์ชุดเดิมให้เปิดครบก่อน'
$origSrv = Join-Path $orig 'game-server'
Check (Test-Path -LiteralPath $origSrv) 'มีโฟลเดอร์ game-server' $origSrv
& (Join-Path $PWD 'toolkit\_เครื่องมือ\patch_cfg.ps1') -ServerDir $origSrv -Ip '127.0.0.1' -Pw $env:SA_PW 2>&1 | ForEach-Object { Log ('    ' + $_) }
& (Join-Path $PWD 'toolkit\_เครื่องมือ\start_original.ps1') -ServerDir $origSrv -Ip '127.0.0.1' -WaitSession 45 -WaitField 240 -WaitAgent 150 -WaitLogin 90 2>&1 | ForEach-Object { Log ('    ' + $_) }
$upOk = $true
foreach ($pt in 6000, 6103, 6104, 6161) { if (-not (Get-NetTCPConnection -State Listen -LocalPort $pt -ErrorAction SilentlyContinue)) { $upOk = $false } }
Check $upOk 'เซิร์ฟเวอร์ 4 ตัวเปิดครบ'

Hdr 'C2) ดูโครงสร้างตาราง UserInfo + ไฟล์ตั้งค่า client'
$sql = "SELECT COLUMN_NAME + ' ' + DATA_TYPE + CASE WHEN IS_NULLABLE='YES' THEN ' null' ELSE '' END FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='UserInfo' ORDER BY ORDINAL_POSITION"
try {
    $cols = (Invoke-Sqlcmd -ServerInstance '.\SQLEXPRESS' -Database 'RanUser' -Username 'sa' -Password $env:SA_PW -Query $sql -ErrorAction Stop | ForEach-Object { $_.Column1 })
    Log ('    UserInfo: ' + ($cols -join ' | '))
} catch { Log ('    อ่าน schema ไม่ได้: ' + $_.Exception.Message) }
foreach ($f in 'param.ini', 'option.ini', 'config.ini') {
    $fp = Join-Path $origSrv $f
    if (Test-Path -LiteralPath $fp) {
        $ln = (Get-Item -LiteralPath $fp).Length
        Log ("    --- $f ($ln B) ---")
        Get-Content -LiteralPath $fp -ErrorAction SilentlyContinue | Select-Object -First 20 | ForEach-Object { Log ('      ' + $_) }
    } else { Log "    ไม่มี $f" }
}

Hdr 'C3) สร้าง account ทดสอบ'
$acc = 'test01'; $pw2 = 'test1234'
$md5 = (Get-FileHash -InputStream ([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($pw2))) -Algorithm MD5).Hash.ToLower()
Info "account=$acc  md5(pass)=$md5"
$trySql = @(
    "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc';
     INSERT INTO UserInfo (UserNum,UserName,UserPass,UserAge,UserEmail,UserMacAddr,UserIp) VALUES (9001,'$acc','$md5',30,'','','')",
    "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc';
     INSERT INTO UserInfo (UserNum,UserName,UserPass,UserAge) VALUES (9001,'$acc','$md5',30)",
    "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc';
     INSERT INTO UserInfo (UserName,UserPass,UserAge) VALUES ('$acc','$md5',30)"
)
$made = $false
foreach ($q in $trySql) {
    try { Invoke-Sqlcmd -ServerInstance '.\SQLEXPRESS' -Database 'RanUser' -Username 'sa' -Password $env:SA_PW -Query $q -ErrorAction Stop | Out-Null; $made = $true; break }
    catch { Log ('    ลองไม่ผ่าน: ' + $_.Exception.Message) }
}
Check $made 'สร้าง account test01 / test1234 ใน RanUser.UserInfo'

Hdr 'C4) เปิด client (MiniA.exe)'
$exe = Join-Path $origSrv 'MiniA.exe'
Check (Test-Path -LiteralPath $exe) 'มี MiniA.exe' $exe
if (Test-Path -LiteralPath $exe) {
    try {
        $cp = Start-Process -FilePath $exe -WorkingDirectory $origSrv -PassThru
        Info "เปิด client pid=$($cp.Id)"
    } catch { Log ('    เปิดไม่ได้: ' + $_.Exception.Message) }
    foreach ($w in 6, 8, 10, 12, 15) {
        Start-Sleep -Seconds $w
        try {
            $cp.Refresh()
            Info ("ผ่านไป ~" + $w + " วิ: ram=" + [math]::Round($cp.WorkingSet64/1MB) + "MB responding=" + $cp.Responding + " title='" + $cp.MainWindowTitle + "'")
        } catch { Info 'client ปิดไปแล้ว' }
        Shot ("client-" + $w)
        if ($W32ok) { try { [W32]::ForPid([uint32]$cp.Id) | Select-Object -First 20 | ForEach-Object { Log ('    [client] ' + $_) } } catch { } }
    }
}
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
