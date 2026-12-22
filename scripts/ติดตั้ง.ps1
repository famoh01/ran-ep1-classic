$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Definition
$E = [Text.Encoding]::GetEncoding(1252)

Write-Host "=================================================================="
Write-Host "  ติดตั้งชุด EP1 - วางทับไฟล์เดิม (สำรองไฟล์เก่าให้อัตโนมัติ)"
Write-Host "=================================================================="
Write-Host ""

$clientDir = Read-Host " โฟลเดอร์ client (ที่มี param.ini ข้างใน) เช่น D:\Ran Online"
if (-not (Test-Path (Join-Path $clientDir 'param.ini'))) {
    Write-Host " ❌ หา param.ini ไม่เจอในโฟลเดอร์นี้ - ยกเลิก"; exit 1
}

$serverDir = Read-Host " โฟลเดอร์เซิร์ฟเวอร์ (ที่มี cfg ข้างใน) เช่น D:\RanServer"
if (-not (Test-Path (Join-Path $serverDir 'cfg'))) {
    Write-Host " ❌ หาโฟลเดอร์ cfg ไม่เจอ - ยกเลิก"; exit 1
}

$ip   = Read-Host " IP เซิร์ฟเวอร์ (127.0.0.1 ถ้าเปิดเครื่องเดียว)"
$pass = Read-Host " รหัสผ่าน SQL ของ sa"

$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
function Backup($path) {
    if (Test-Path $path) {
        Copy-Item $path "$path.bak_$stamp" -Force
        Write-Host ("   สำรอง: {0}.bak_{1}" -f (Split-Path $path -Leaf), $stamp)
    }
}

Write-Host ""
Write-Host "[1/4] เติม IP + รหัสผ่าน ลง cfg (4 ไฟล์)"
Get-ChildItem (Join-Path $root 'server\cfg') -Filter *.ini | ForEach-Object {
    $t = [IO.File]::ReadAllText($_.FullName, $E)
    $t = $t.Replace('YOUR_SERVER_IP', $ip).Replace('YOUR_DB_PASSWORD', $pass)
    [IO.File]::WriteAllText($_.FullName, $t, $E)
    Write-Host ("   {0} -> IP {1}" -f $_.Name, $ip)
}

Write-Host "[2/4] วางทับฝั่ง client"
$dst = Join-Path $clientDir 'param.ini';                 Backup $dst; Copy-Item (Join-Path $root 'client\param.ini') $dst -Force
$dst = Join-Path $clientDir 'data\glogic\glogic.rcc';    Backup $dst; Copy-Item (Join-Path $root 'client\data\glogic\glogic.rcc') $dst -Force
Write-Host "   param.ini + data\glogic\glogic.rcc เรียบร้อย"

Write-Host "[3/4] วางทับฝั่งเซิร์ฟเวอร์"
foreach ($f in (Get-ChildItem (Join-Path $root 'server\cfg') -Filter *.ini)) {
    $dst = Join-Path $serverDir ('cfg\' + $f.Name); Backup $dst; Copy-Item $f.FullName $dst -Force
}
$srvGlogicDir = Join-Path $serverDir 'glogic'
if (Test-Path $srvGlogicDir) {
    $dst = Join-Path $srvGlogicDir 'glogic.rcc'; Backup $dst
    Copy-Item (Join-Path $root 'server\glogic\glogic.rcc') $dst -Force
    Write-Host "   เซิร์ฟเวอร์: glogic\glogic.rcc"
} elseif (Test-Path (Join-Path $serverDir 'glogic.rcc')) {
    $dst = Join-Path $serverDir 'glogic.rcc'; Backup $dst
    Copy-Item (Join-Path $root 'server\glogic\glogic.rcc') $dst -Force
    Write-Host "   เซิร์ฟเวอร์: glogic.rcc (ไฟล์เดี่ยวในโฟลเดอร์หลัก)"
} else {
    New-Item -ItemType Directory -Path $srvGlogicDir -Force | Out-Null
    Copy-Item (Join-Path $root 'server\glogic\glogic.rcc') (Join-Path $srvGlogicDir 'glogic.rcc') -Force
    Write-Host "   ⚠ ไม่พบโฟลเดอร์ glogic ของเซิร์ฟเวอร์ -> สร้างให้ที่ <server>\glogic\glogic.rcc"
    Write-Host "     ถ้าเซิร์ฟเวอร์ของคุณอ่าน glogic จากที่อื่น ให้ย้ายไฟล์นี้ไปวางให้ตรงที่เดิมครับ"
}

Write-Host "[4/4] ตรวจผลด้วย 2_ทดสอบหลังติดตั้ง.bat ได้เลย"
Write-Host ""
Write-Host "✅ ติดตั้งเสร็จ — ไฟล์เก่าถูกสำรองเป็น *.bak_$stamp ทุกไฟล์"
Write-Host "   (อยากย้อนกลับ: เปลี่ยนชื่อไฟล์ .bak_$stamp กลับเป็นชื่อเดิม)"
