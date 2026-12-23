@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"
echo ============================================================
echo   ตั้งค่า IP + รหัสผ่าน SQL ให้เซิร์ฟเวอร์ EP1 (แก้ 4 ไฟล์ ini)
echo ============================================================
echo.
echo   ค่าใน cfg ตอนนี้เป็นที่วางไว้: YOUR_SERVER_IP / YOUR_DB_PASSWORD
echo   - ถ้าเล่นเครื่องเดียวกับเซิร์ฟเวอร์ พิมพ์  127.0.0.1
echo   - ถ้าให้เครื่องอื่นต่อเข้ามา ใส่ IP เครื่องเซิร์ฟเวอร์ เช่น 192.168.1.50
echo.
set "IP="
set /p IP= IP เซิร์ฟเวอร์ : 
if "%IP%"=="" (echo ยกเลิก & pause & exit /b 1)
set "PW="
set /p PW= รหัสผ่าน sa ของ SQL Server : 
if "%PW%"=="" (echo ยกเลิก & pause & exit /b 1)

set "IP=%IP%" & set "PW=%PW%"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ip=$env:IP; $pw=$env:PW; $enc=[Text.Encoding]::GetEncoding(1252);" ^
  "Get-ChildItem 'cfg\*.ini' | ForEach-Object { $p=$_.FullName; $t=[IO.File]::ReadAllText($p,$enc); $n=($t.Split('YOUR_SERVER_IP').Length-1)+($t.Split('YOUR_DB_PASSWORD').Length-1); $t=$t.Replace('YOUR_SERVER_IP',$ip).Replace('YOUR_DB_PASSWORD',$pw); [IO.File]::WriteAllText($p,$t,$enc); Write-Host ('  แก้ ' + $_.Name + '  ' + $n + ' จุด') }"

echo.
echo เสร็จแล้ว — ตรวจซ้ำได้ที่ไฟล์ cfg\[1..4]Svr*.ini
echo ขั้นต่อไป: 1) restore ฐานข้อมูล 4 ตัว (ดู README)  2) ดับเบิลคลิก 2_เริ่มเซิร์ฟเวอร์.bat
echo.
pause
