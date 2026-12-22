$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Definition
$E = [Text.Encoding]::GetEncoding(1252)

Write-Host "=================================================================="
Write-Host "  ตรวจสอบหลังติดตั้ง EP1 (Ran Online EP1 Classic)"
Write-Host "=================================================================="
Write-Host ""
$clientDir = Read-Host " โฟลเดอร์ client ที่ติดตั้งไปแล้ว"
$serverDir = Read-Host " โฟลเดอร์เซิร์ฟเวอร์ที่ติดตั้งไปแล้ว"

$pairs = @(
    @{ tree = 'client\param.ini';                     full = Join-Path $clientDir 'param.ini' },
    @{ tree = 'client\data\glogic\glogic.rcc';        full = Join-Path $clientDir 'data\glogic\glogic.rcc' },
    @{ tree = 'server\cfg\[1]SvrSession.ini';         full = Join-Path $serverDir 'cfg\[1]SvrSession.ini' },
    @{ tree = 'server\cfg\[2]SvrField.ini';           full = Join-Path $serverDir 'cfg\[2]SvrField.ini' },
    @{ tree = 'server\cfg\[3]SvrAgent.ini';           full = Join-Path $serverDir 'cfg\[3]SvrAgent.ini' },
    @{ tree = 'server\cfg\[4]SvrLogin.ini';           full = Join-Path $serverDir 'cfg\[4]SvrLogin.ini' }
)

Write-Host ""
Write-Host "--- 1) ไฟล์ตรงกับต้นแบบไหม (md5) ---"
$ok = 0
foreach ($p in $pairs) {
    if (-not (Test-Path $p.full)) { Write-Host ("   ❌ ไม่มีไฟล์: {0}" -f $p.full); continue }
    $a = (Get-FileHash (Join-Path $root $p.tree) -Algorithm MD5).Hash
    $b = (Get-FileHash $p.full -Algorithm MD5).Hash
    if ($a -eq $b) { Write-Host ("   ✅ {0}" -f (Split-Path $p.full -Leaf)); $ok++ }
    else           { Write-Host ("   ⚠ {0} ต่างจากต้นแบบ (อาจถูกแก้ต่อ - ปกติถ้าแก้ IP/รหัสใน ini)" -f (Split-Path $p.full -Leaf)) }
}
Write-Host ("   ตรงกัน {0}/{1} ไฟล์ (ini จะต่างเพราะเราเติม IP/รหัสให้)" -f $ok, $pairs.Count)

Write-Host ""
Write-Host "--- 2) ชื่อเซิร์ฟเวอร์ใน ini ---"
Get-ChildItem (Join-Path $serverDir 'cfg') -Filter *.ini | ForEach-Object {
    $t = [IO.File]::ReadAllText($_.FullName, $E)
    $m = [Regex]::Match($t, '(?m)^server_name\s+(\S+)')
    $ph = ([Regex]::Matches($t, 'YOUR_SERVER_IP|YOUR_DB_PASSWORD')).Count
    Write-Host ("   {0} : {1}   (placeholder ค้าง = {2})" -f $_.Name, $m.Groups[1].Value, $ph)
}

Write-Host ""
Write-Host "--- 3) ชื่อบนหน้าต่างเกม (ถอด param.ini) ---"
$p = Join-Path $clientDir 'param.ini'
$raw = [IO.File]::ReadAllBytes($p)
$aes = [System.Security.Cryptography.Aes]::Create(); $aes.Mode='ECB'; $aes.Padding='None'
$kb = [Text.Encoding]::ASCII.GetBytes('32165479@#!$!@EWCXCXZDASDFIO*#@')
$key = New-Object byte[] 32; [Array]::Copy($kb, $key, [Math]::Min($kb.Length,32)); $aes.Key = $key
$body = New-Object byte[] ($raw.Length - 4); [Array]::Copy($raw, 4, $body, 0, $raw.Length - 4)
$pt = $aes.CreateDecryptor().TransformFinalBlock($body, 0, $body.Length)
$txt = $E.GetString($pt).TrimEnd([char]0)
$title = [Regex]::Match($txt, 'Title\s*=\s*[^\r\n]*').Value
Write-Host ("   {0}" -f $title)
if ($title -like '*EP1 Classic*') { Write-Host "   ✅ ชื่อถูกต้อง" } else { Write-Host "   ⚠ ชื่อยังไม่ใช่ Ran Online EP1 Classic" }

Write-Host ""
Write-Host "--- 4) ขนาดไฟล์ glogic ---"
$g = Get-Item (Join-Path $clientDir 'data\glogic\glogic.rcc')
Write-Host ("   glogic.rcc = {0:N0} ไบต์ (ต้องได้ 1,953,152)" -f $g.Length)
if ($g.Length -eq 1953152) { Write-Host "   ✅ ขนาดถูกต้อง" } else { Write-Host "   ❌ ขนาดไม่ตรง" }
Write-Host ""
Write-Host "เสร็จการตรวจสอบ"
