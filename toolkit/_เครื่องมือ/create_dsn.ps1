param(
    [string]$SqlServer = '(local)',
    [string]$User = 'sa',
    [string]$Pass = '',
    [string[]]$Names = @('RanUser', 'RanLog', 'RanGame1', 'RanShop')
)
$ErrorActionPreference = 'Continue'
Write-Host "=== สร้าง ODBC DSN 32-bit (User DSN) 4 ตัว: $($Names -join ', ') ==="
$ok = 0; $bad = 0
foreach ($n in $Names) {
    try {
        Get-OdbcDsn -Name $n -DsnType User -Platform '32-bit' -ErrorAction SilentlyContinue | Remove-OdbcDsn -ErrorAction SilentlyContinue
        Add-OdbcDsn -Name $n -DriverName 'SQL Server' -DsnType User -Platform '32-bit' `
            -SetPropertyValue @("Server=$SqlServer", "Database=$n") -ErrorAction Stop
        Write-Host ("  OK   DSN $n  ->  $SqlServer / $n") -ForegroundColor Green
        $ok++
    } catch {
        Write-Host ("  [X]  สร้าง DSN $n ไม่ได้: " + $_.Exception.Message) -ForegroundColor Red
        $bad++
    }
}
Write-Host ''
if ($Pass) {
    $probe = Join-Path $env:TEMP 'dsn_probe.ps1'
    @"
`$res = @()
foreach (`$n in @('RanUser','RanLog','RanGame1','RanShop')) {
  try {
    `$c = New-Object System.Data.Odbc.OdbcConnection("DSN=`$n;Uid=$User;Pwd=$Pass")
    `$c.Open(); `$cmd = `$c.CreateCommand(); `$cmd.CommandText = 'SELECT 1'; `$null = `$cmd.ExecuteScalar(); `$c.Close()
    `$res += "OK `$n"
  } catch { `$res += ("FAIL `$n : " + `$_.Exception.Message) }
}
`$res | ForEach-Object { Write-Output `$_ }
"@ | Out-File $probe -Encoding ascii
    Write-Host '=== ทดสอบต่อจริงจากโปรแกรม 32-bit (แบบเดียวกับที่เซิร์ฟเวอร์ทำ) ==='
    $r = & "$env:WINDIR\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $probe 2>&1
    $r | ForEach-Object { Write-Host ('  ' + $_) }
}
Write-Host ''
Write-Host "สร้างเสร็จ: สำเร็จ $ok / ผิดพลาด $bad"
exit $bad
