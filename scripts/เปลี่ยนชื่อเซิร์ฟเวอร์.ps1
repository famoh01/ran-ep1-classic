# =====================================================================
#  เปลี่ยนชื่อเซิร์ฟเวอร์  (รันผ่าน เปลี่ยนชื่อเซิร์ฟเวอร์.bat หรือคลิกขวา Run with PowerShell)
#  ใช้ได้ไม่จำกัดครั้ง — จำชื่อเดิมเองจากไฟล์ ไม่ต้องพิมพ์ชื่อเก่า
# =====================================================================
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Definition

Write-Host "=========================================================="
Write-Host " เปลี่ยนชื่อเซิร์ฟเวอร์ Ran Online EP1"
Write-Host "=========================================================="
Write-Host ""
Write-Host " ชื่อปัจจุบัน: ini = RanEP1_* , client Title = Ran Online EP1 Classic"
Write-Host ""
$base = Read-Host " ชื่อใหม่ (ไม่มีช่องว่าง) เช่น RanEP1 / MyServer"
if ([string]::IsNullOrWhiteSpace($base)) { Write-Host "ยกเลิก"; exit 1 }
$full = Read-Host " ชื่อเต็มบนหน้าต่างเกม (เว้นว่าง = คงชื่อเดิม)"
if ([string]::IsNullOrWhiteSpace($full)) { $full = "Ran Online EP1 Classic" }
$base = $base.Trim(); $full = $full.Trim()

# ---------- 1) ไฟล์ ini ของเซิร์ฟเวอร์ ----------
$sfx = @{ 'SvrSession' = 'Session'; 'SvrField' = 'Field'; 'SvrAgent' = 'Agent'; 'SvrLogin' = 'Login' }
$enc1252 = [Text.Encoding]::GetEncoding(1252)

Get-ChildItem (Join-Path $root 'server_cfg') -Filter *.ini | ForEach-Object {
    $s = 'Session'
    foreach ($k in $sfx.Keys) { if ($_.Name -like "*$k*") { $s = $sfx[$k] } }

    $t = [IO.File]::ReadAllText($_.FullName, $enc1252)

    $t = [Regex]::Replace($t, '(?m)^(server_name\s+)\S+',   { param($m) $m.Groups[1].Value + $base + '_' + $s })
    $t = [Regex]::Replace($t, '(?m)^(session_server\s+)\S+', { param($m) $m.Groups[1].Value + $base + '_Session' })
    $t = [Regex]::Replace($t, '(?m)^(agent_server\s+)\S+',   { param($m) $m.Groups[1].Value + $base + '_Agent' })
    $t = [Regex]::Replace($t, '(?m)^(field_server\s+\d+\s+\d+\s+)\S+', { param($m) $m.Groups[1].Value + $base + '_Field' })

    [IO.File]::WriteAllText($_.FullName, $t, $enc1252)
    Write-Host ("  ini : {0}  ->  {1}_{2}" -f $_.Name, $base, $s)
}

# ---------- 2) ชื่อบนหน้าต่างเกม (client\param.ini, Rijndael-ECB v5) ----------
$p = Join-Path $root 'client\param.ini'
if (Test-Path $p) {
    $raw = [IO.File]::ReadAllBytes($p)
    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Mode = 'ECB'; $aes.Padding = 'None'
    $kb = [Text.Encoding]::ASCII.GetBytes('32165479@#!$!@EWCXCXZDASDFIO*#@')
    $key = New-Object byte[] 32
    [Array]::Copy($kb, $key, [Math]::Min($kb.Length, 32))
    $aes.Key = $key

    $body = New-Object byte[] ($raw.Length - 4)
    [Array]::Copy($raw, 4, $body, 0, $raw.Length - 4)

    $dec = $aes.CreateDecryptor()
    $pt = $dec.TransformFinalBlock($body, 0, $body.Length)
    $txt = $enc1252.GetString($pt).TrimEnd([char]0)

    $txt = [Regex]::Replace($txt, 'Title\s*=\s*[^\r\n]*', 'Title= ' + $full)

    $bytes = $enc1252.GetBytes($txt + "`r`n")
    if ($bytes.Length % 16 -ne 0) { $bytes = $bytes + (New-Object byte[] (16 - $bytes.Length % 16)) }

    $encr = $aes.CreateEncryptor()
    $ct = $encr.TransformFinalBlock($bytes, 0, $bytes.Length)

    $out = New-Object byte[] (4 + $ct.Length)
    $out[0] = 5; $out[1] = 0; $out[2] = 0; $out[3] = 0
    [Array]::Copy($ct, 0, $out, 4, $ct.Length)
    [IO.File]::WriteAllBytes($p, $out)
    Write-Host ("  client param.ini  ->  Title = {0}" -f $full)
} else {
    Write-Host "  (ไม่พบ client\param.ini - ข้ามขั้นตอนชื่อบนหน้าต่างเกม)"
}

Write-Host ""
Write-Host "เสร็จแล้ว:"
Write-Host "  - คัดลอก server_cfg\*.ini ไปทับในโฟลเดอร์ cfg ของเซิร์ฟเวอร์"
Write-Host "  - คัดลอก client\param.ini ไปทับในโฟลเดอร์ client"
