param(
    [Parameter(Mandatory=$true)][string]$ServerDir,
    [string]$Ip = '127.0.0.1',
    [string]$Pw = ''
)
$ErrorActionPreference = 'Stop'
function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }

$cfgDir = Join-Path $ServerDir 'cfg'
if (-not (Test-Path -LiteralPath $cfgDir)) { Say "  [X] ไม่พบโฟลเดอร์ cfg ใน: $ServerDir" Red; exit 1 }
Say "=== แก้ cfg ของเซิร์ฟเวอร์เดิม -> IP $Ip ===" Cyan

$files = Get-ChildItem -LiteralPath $cfgDir -Filter '*.cfg' -ErrorAction SilentlyContinue
if (-not $files) { Say '  [X] ไม่พบไฟล์ .cfg' Red; exit 1 }

$oldPw = @('SSBNgx', 'YOUR_DB_PASSWORD', 'nankoh2011')
$changed = 0
foreach ($f in $files) {
    $raw = Get-Content -LiteralPath $f.FullName -Raw -Encoding Default
    $txt = $raw

    # 1) IP: แทนที่ IP อะไรก็ได้ที่อยู่ในคีย์ที่เกี่ยวกับ IP/เซิร์ฟเวอร์
    $txt = [regex]::Replace($txt, '(?im)^(\s*server_ip\s+)\S+', "`${1}$Ip")
    $txt = [regex]::Replace($txt, '(?im)^(\s*session_server\s+\S+\s+)\S+', "`${1}$Ip")
    $txt = [regex]::Replace($txt, '(?im)^(\s*agent_server\s+\S+\s+)\S+', "`${1}$Ip")
    $txt = [regex]::Replace($txt, '(?im)^(\s*field_server\s+\d+\s+\d+\s+\S+\s+)\S+', "`${1}$Ip")

    # 2) รหัสผ่าน sa
    if ($Pw) {
        foreach ($op in $oldPw) { $txt = $txt -replace [regex]::Escape($op), $Pw }
        $txt = [regex]::Replace($txt, '(?im)^(\s*\S*odbc_pass\s+)\S+', "`${1}$Pw")
        $txt = [regex]::Replace($txt, '(?im)^(\s*session_server\s+\S+\s+\S+\s+\d+\s+\S+\s+)\S+', "`${1}$Pw")
    }

    if ($txt -ne $raw) {
        [System.IO.File]::WriteAllText($f.FullName, $txt, [System.Text.Encoding]::Default)
        Say ("  แก้แล้ว: " + $f.Name) Green
        $changed++
    } else {
        Say ("  ไม่ต้องแก้: " + $f.Name) DarkGray
    }
}

Say ''
Say '=== ค่าที่ใช้จริงใน cfg ===' Cyan
foreach ($f in $files) {
    Say ("  [" + $f.Name + "]") Yellow
    Get-Content -LiteralPath $f.FullName -Encoding Default |
        Where-Object { $_ -match '^\s*(server_ip|server_service_port|server_control_port|session_server|field_server|agent_server|\w*odbc_name|\w*odbc_pass)' } |
        ForEach-Object { Say ('    ' + $_.Trim()) DarkGray }
}
Say ''
Say "แก้ไป $changed ไฟล์" Green

# ตรวจว่าไม่เหลือ IP ภายนอกหลงเหลือ
$left = @()
foreach ($f in $files) {
    $t = Get-Content -LiteralPath $f.FullName -Raw -Encoding Default
    if ($t -match '111\.111\.111\.111' -or $t -match 'YOUR_DB_PASSWORD') { $left += $f.Name }
}
if ($left.Count -gt 0) { Say ("  [!] ยังเหลือค่าเดิมใน: " + ($left -join ', ')) Yellow }
exit 0
