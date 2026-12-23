# ============================================================================
#  CLIENT MODE: หา Launcher จาก game-client.rar + สร้าง account + เปิด client
# ============================================================================
function SqlExec([string]$db, [string]$q) {
    $cs = "Server=.\SQLEXPRESS;Database=$db;User Id=sa;Password=$($env:SA_PW);TrustServerCertificate=True;Encrypt=False"
    $cn = New-Object System.Data.SqlClient.SqlConnection $cs
    $cn.Open()
    $cmd = $cn.CreateCommand(); $cmd.CommandText = $q; $cmd.CommandTimeout = 60
    $rd = $cmd.ExecuteReader()
    $rows = @()
    while ($rd.Read()) { $vals = @(); for ($i = 0; $i -lt $rd.FieldCount; $i++) { $vals += [string]$rd.GetValue($i) }; $rows += ($vals -join ' ') }
    $rd.Close(); $cn.Close()
    return $rows
}

Hdr 'C2) ดูโครงสร้างตาราง UserInfo'
try {
    $cols = SqlExec 'RanUser' "SELECT COLUMN_NAME + ':' + DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='UserInfo' ORDER BY ORDINAL_POSITION"
    Log ('    UserInfo: ' + ($cols -join ' | '))
} catch { Log ('    อ่าน schema ไม่ได้: ' + $_.Exception.Message) }

Hdr 'C3) สร้าง account ทดสอบ test01 / test1234'
$acc = 'test01'; $pw2 = 'test1234'
$md5 = (Get-FileHash -InputStream ([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($pw2))) -Algorithm MD5).Hash.ToLower()
Info "md5(pass)=$md5"
$made = $false
foreach ($q in @(
  "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'; INSERT INTO UserInfo (UserNum,UserName,UserPass,UserAge) VALUES (9001,'$acc','$md5',30)",
  "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'; INSERT INTO UserInfo (UserName,UserPass,UserAge) VALUES ('$acc','$md5',30)",
  "IF EXISTS(SELECT 1 FROM UserInfo WHERE UserName='$acc') DELETE FROM UserInfo WHERE UserName='$acc'; INSERT INTO UserInfo (UserName,UserPass) VALUES ('$acc','$md5')"
)) {
    try { SqlExec 'RanUser' $q | Out-Null; $made = $true; break } catch { Log ('    ลองไม่ผ่าน: ' + $_.Exception.Message) }
}
Check $made 'สร้าง account ใน RanUser.UserInfo'
if ($made) { try { Log ('    ตรวจ: ' + ((SqlExec 'RanUser' "SELECT UserName+' / '+UserPass FROM UserInfo") -join ', ')) } catch { } }

Hdr 'C4) โหลด game-client.rar มาหา Launcher'
$clientRar = Join-Path $env:RUNNER_TEMP 'game-client.rar'
$clientDir = Join-Path $env:RUNNER_TEMP 'clientx'
New-Item -ItemType Directory -Path $clientDir -Force | Out-Null
$url = 'https://drive.usercontent.google.com/download?id=1dprZhYkad4O2qRhrc_9FSxFStsrqlTnS&export=download&confirm=t'
try {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    curl.exe -L --retry 2 --max-time 1500 -o $clientRar $url 2>&1 | Select-Object -Last 2 | ForEach-Object { Log ('    ' + $_) }
    $sw.Stop()
    Info ("โหลดเสร็จ " + [math]::Round((Get-Item $clientRar).Length/1MB) + " MB ใน " + [int]$sw.Elapsed.TotalSeconds + " วิ")
} catch { Log ('    โหลดไม่ได้: ' + $_.Exception.Message) }
$sz = 0; try { $sz = (Get-Item $clientRar).Length } catch { }
Check ($sz -gt 100MB) 'ดาวน์โหลด game-client.rar สำเร็จ' ("$([math]::Round($sz/1MB)) MB")
if ($sz -gt 100MB) {
    $sevenZip = 'C:\ProgramData\Chocolatey\bin\7z.exe'
    if (-not (Test-Path $sevenZip)) { $sevenZip = (Get-Command 7z -ErrorAction SilentlyContinue).Source }
    Log '    --- ไฟล์ .exe ใน client ---'
    & $sevenZip l -p'S.M.CW.' $clientRar 2>&1 | Select-String -Pattern '\.exe' | Select-Object -First 25 | ForEach-Object { Log ('      ' + $_.Line) }
    Log '    --- แตกเฉพาะ exe + ini + dll ---'
    & $sevenZip x -p'S.M.CW.' -o"$clientDir" -y $clientRar '*.exe' '*.ini' '*.dll' 2>&1 | Select-Object -Last 3 | ForEach-Object { Log ('      ' + $_) }
    Get-ChildItem -LiteralPath $clientDir -Recurse -Filter '*.exe' -ErrorAction SilentlyContinue | Select-Object -First 20 | ForEach-Object { Log ('      EXE: ' + $_.FullName.Replace($clientDir, '') + '  ' + [math]::Round($_.Length/1KB) + ' KB') }
}
$report | Out-File (Join-Path $out 'report.txt') -Encoding utf8
