param([Parameter(Mandatory=$true)][string]$ParamPath,[Parameter(Mandatory=$true)][string]$Ip)
$ErrorActionPreference='Stop'
if(-not (Test-Path $ParamPath)){ Write-Host '      [!] ไม่พบ client param.ini - ข้าม'; exit 1 }
$raw=[Text.Encoding]::ASCII.GetBytes('32165479@#!$!@EWCXCXZDASDFIO*#@')
$key=New-Object byte[] 32
[Array]::Copy($raw,$key,$raw.Length)   # คีย์ 31 ไบต์ + NUL ให้ครบ 32 (AES-256)
$d=[IO.File]::ReadAllBytes($ParamPath)
if($d.Length -lt 36){ Write-Host '      [!] param.ini เล็กเกินไป - ข้าม'; exit 1 }
$aes=[Security.Cryptography.Aes]::Create()
$aes.Mode='ECB'; $aes.Padding='None'; $aes.Key=$key
$body=New-Object byte[] ($d.Length-4)
[Array]::Copy($d,4,$body,0,$body.Length)
try{ $plain=$aes.CreateDecryptor().TransformFinalBlock($body,0,$body.Length) }catch{ Write-Host '      [!] ถอด param.ini ไม่ได้ - ข้าม'; exit 1 }
$text=[Text.Encoding]::GetEncoding(1252).GetString($plain)
$new=$text
foreach($k in @('LoginAddress','HttpAddress','strNewsURL','strConnectionURL')){
    $new=[regex]::Replace($new,'(?im)^(\s*'+$k+'\s*=\s*)\S+','${1}'+$Ip.Replace('$','$$'))
}
if($new -eq $text){ Write-Host '      client param.ini ตั้งไว้แล้ว - ไม่ต้องแก้'; exit 0 }
$out=[Text.Encoding]::GetEncoding(1252).GetBytes($new)
$pad=16-($out.Length % 16); if($pad -eq 16){$pad=0}
$buf=New-Object byte[] ($out.Length+$pad)
[Array]::Copy($out,0,$buf,0,$out.Length)
$enc2=$aes.CreateEncryptor().TransformFinalBlock($buf,0,$buf.Length)
$res=New-Object byte[] (4+$enc2.Length)
[BitConverter]::GetBytes([uint32]5).CopyTo($res,0)
$enc2.CopyTo($res,4)
[IO.File]::WriteAllBytes($ParamPath,$res)
Write-Host ('      แก้ client param.ini -> ' + $Ip + ' แล้ว')
exit 0
