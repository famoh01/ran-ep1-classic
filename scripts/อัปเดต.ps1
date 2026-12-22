$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Definition
$E = [Text.Encoding]::GetEncoding(1252)

Write-Host "=================================================================="
Write-Host "  อัปเดต EP1 + เปลี่ยนชื่อ เป็น 'Ran Online EP1 Classic'"
Write-Host "  เขียนทับ 'เข้าไปใน' Ran Online.zip ตัวเดิม (สำรองก่อนทุกครั้ง)"
Write-Host "=================================================================="
Write-Host ""

# ---------- หาไฟล์ zip ----------
$zipPath = Read-Host " path ของ Ran Online.zip (หรือโฟลเดอร์ที่มีไฟล์นี้)"
if (Test-Path $zipPath -PathType Container) {
    $cand = Get-ChildItem $zipPath -Filter 'Ran Online.zip' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cand) { Write-Host " ❌ ไม่พบ Ran Online.zip ในโฟลเดอร์นี้"; exit 1 }
    $zipPath = $cand.FullName
}
if (-not (Test-Path $zipPath)) { Write-Host " ❌ ไม่พบไฟล์ zip"; exit 1 }
Write-Host ("   ใช้ไฟล์: {0}" -f $zipPath)

$use150 = Read-Host " ใช้เวอร์ชันตัน 150 หรือไม่? (ตัน 197 = กด Enter)"
$rccSrc = Join-Path $root 'ไฟล์แก้แล้ว\glogic.rcc'
if ($use150 -match '^(y|Y|150)') { $rccSrc = Join-Path $root 'ไฟล์แก้แล้ว\glogic_Lv150.rcc' }

# ---------- รายการที่จะเขียนทับ ----------
$B = Join-Path $root 'ไฟล์แก้แล้ว'
$pairs = @(
    @{ entry = 'param.ini';                  src = Join-Path $B 'param.ini' },        # ชื่อบนหน้าต่างเกม
    @{ entry = 'config.ini';                 src = Join-Path $B 'config.ini' },       # ชื่อบนตัว launcher
    @{ entry = 'MiniA.exe';                  src = Join-Path $B 'MiniA.exe' },        # ชื่อฝังในตัวอัปเดต
    @{ entry = 'data/glogic/glogic.rcc';     src = $rccSrc }                          # ข้อมูลเกม EP1
)
Write-Host ""
Write-Host " จะเขียนทับ 4 ไฟล์:"
foreach ($p in $pairs) { Write-Host ("   {0,-26} <- {1}" -f $p.entry, (Split-Path $p.src -Leaf)) }

# ---------- พื้นที่ว่าง ----------
$size = (Get-Item $zipPath).Length
$driveLetter = (Split-Path $zipPath -Qualifier).TrimEnd(':')
$free = (Get-PSDrive $driveLetter).Free
Write-Host (" ขนาด zip {0:N0} ไบต์ · พื้นที่ว่าง {1:N0} ไบต์" -f $size, $free)
if ($free -lt $size) { Write-Host " ❌ พื้นที่ว่างไม่พอสำหรับสำรองไฟล์ (ต้องมีอย่างน้อยเท่าขนาด zip)"; exit 1 }

# ---------- 1) สำรอง ----------
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$bak = "$zipPath.bak_$stamp"
Write-Host ""
Write-Host "[1/4] สำรองไฟล์เดิม -> $(Split-Path $bak -Leaf)"
Copy-Item $zipPath $bak -Force
Write-Host "   สำรองเสร็จ"

# ---------- 2) เขียนทับ ----------
Write-Host "[2/4] เขียนทับ entry ใน zip (ไฟล์ 1.9GB ใช้เวลา 5-15 นาที รอจนจบ)"
$sevenZip = $null
foreach ($c in @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe", "7z.exe")) {
    if (Get-Command $c -ErrorAction SilentlyContinue) { $sevenZip = $c; break }
}
if ($sevenZip) {
    Write-Host "   ใช้ 7-Zip: $sevenZip"
    $stage = Join-Path $env:TEMP ("ep1_stage_$stamp")
    New-Item -ItemType Directory -Path (Join-Path $stage 'data\glogic') -Force | Out-Null
    foreach ($p in $pairs) {
        $dst = Join-Path $stage ($p.entry -replace '/', '\')
        New-Item -ItemType Directory -Path (Split-Path $dst -Parent) -Force | Out-Null
        Copy-Item $p.src $dst -Force
    }
    Push-Location $stage
    & $sevenZip a -tzip -mx=5 $zipPath "param.ini" "config.ini" "MiniA.exe" "data" | Out-Null
    Pop-Location
    Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
} else {
    Write-Host "   ใช้ระบบ .NET (ไม่ต้องลงโปรแกรมเพิ่ม)"
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::Open($zipPath, 'Update')
    try {
        foreach ($p in $pairs) {
            $old = $zip.GetEntry($p.entry)
            if ($old) { $old.Delete() }
            $ne  = $zip.CreateEntry($p.entry, [System.IO.Compression.CompressionLevel]::Optimal)
            $s   = $ne.Open()
            $bytes = [IO.File]::ReadAllBytes($p.src)
            $s.Write($bytes, 0, $bytes.Length)
            $s.Close()
            Write-Host ("   เขียน {0} ({1:N0} ไบต์)" -f $p.entry, $bytes.Length)
        }
    } finally { $zip.Dispose() }
}

# ---------- 3) ตรวจสอบ ----------
Write-Host "[3/4] ตรวจสอบ"
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
try {
    Write-Host ("   จำนวน entry = {0:N0} (ต้องเท่าเดิม 21,774)" -f $zip.Entries.Count)
    foreach ($p in $pairs) {
        $e = $zip.GetEntry($p.entry)
        if (-not $e) { Write-Host ("   ❌ ไม่พบ {0}" -f $p.entry); continue }
        $want = (Get-Item $p.src).Length
        $mark = if ($e.Length -eq $want) { "✅" } else { "⚠" }
        Write-Host ("   {0} {1,-26} {2:N0} ไบต์" -f $mark, $p.entry, $e.Length)
    }
} finally { $zip.Dispose() }

# ---------- 4) cfg เซิร์ฟเวอร์ ----------
Write-Host "[4/4] cfg เซิร์ฟเวอร์"
$cfgTarget = Read-Host " โฟลเดอร์ cfg ของเซิร์ฟเวอร์ (เว้นว่าง = ข้าม)"
if (-not [string]::IsNullOrWhiteSpace($cfgTarget)) {
    $ip   = Read-Host "   IP เซิร์ฟเวอร์"
    $pass = Read-Host "   รหัสผ่าน SQL (sa)"
    if (-not (Test-Path $cfgTarget)) { New-Item -ItemType Directory -Path $cfgTarget -Force | Out-Null }
    foreach ($f in (Get-ChildItem (Join-Path $B 'cfg') -Filter *.ini)) {
        $t = [IO.File]::ReadAllText($f.FullName, $E)
        $t = $t.Replace('YOUR_SERVER_IP', $ip).Replace('YOUR_DB_PASSWORD', $pass)
        $dst = Join-Path $cfgTarget $f.Name
        if (Test-Path $dst) { Copy-Item $dst "$dst.bak_$stamp" -Force }
        [IO.File]::WriteAllText($dst, $t, $E)
        Write-Host ("   เขียน {0}" -f $f.Name)
    }
} else { Write-Host "   ข้าม" }

Write-Host ""
Write-Host "✅ เสร็จ — ชื่อเซิร์ฟเวอร์ตอนนี้เป็น 'Ran Online EP1 Classic' ครบทั้ง 3 จุด"
Write-Host ("   zip เดิมสำรองไว้: {0}" -f $bak)
