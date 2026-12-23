@echo off
chcp 65001 >nul
setlocal EnableExtensions
title Ran Online EP1 - เปิดเซิร์ฟเวอร์ชุดเดิม (คลิกเดียว)
set "PS=powershell -NoProfile -ExecutionPolicy Bypass -File"
cd /d "%~dp0"

echo =====================================================================
echo    Ran Online EP1  -  เปิดเซิร์ฟเวอร์ชุดเดิม  ^(game-server.rar^)
echo =====================================================================
echo.
echo   วิธีใช้: ชี้โฟลเดอร์ที่แตกจาก game-server.rar  ^(โฟลเดอร์ที่มี
echo             [1].ServerSession.exe  อยู่ข้างใน^)
echo.
set "SRVDIR="
set /p SRVDIR=  ลากโฟลเดอร์ game-server มาวางตรงนี้ แล้วกด Enter : 
if not defined SRVDIR (echo  [X] ไม่ได้ใส่ค่า & pause & exit /b 1)
set "SRVDIR=%SRVDIR:"=%"
for %%d in ("%SRVDIR%") do set "SRVDIR=%%~fd"
if not exist "%SRVDIR%\[1].ServerSession.exe" (
    echo  [X] ไม่พบ [1].ServerSession.exe ใน: "%SRVDIR%"
    pause & exit /b 1
)
echo.
echo  [1/4] ตั้งค่า IP + รหัส SQL
set "SRVIP="
set /p SRVIP=  IP ที่จะให้เซิร์ฟเวอร์ผูก [127.0.0.1] : 
if not defined SRVIP set "SRVIP=127.0.0.1"
set "SAPW="
set /p SAPW=  รหัสผ่าน sa ของ SQL Server : 
if not defined SAPW (echo  [X] ต้องใส่รหัส sa & pause & exit /b 1)

echo.
echo  [2/4] สร้าง ODBC DSN 32-bit 4 ตัว ^(RanUser/RanLog/RanGame1/RanShop^)
set "SQLSRV="
set /p SQLSRV=  ชื่อ SQL Server / instance [(local)] : 
if not defined SQLSRV set "SQLSRV=(local)"
%PS% "_เครื่องมือ\create_dsn.ps1" -SqlServer "%SQLSRV%" -User "sa" -Pass "%SAPW%"
if errorlevel 1 (
    echo  [X] สร้าง DSN ไม่สำเร็จ - Field/Login จะขึ้น ODBC Connect Failed
    pause & exit /b 1
)

echo.
echo  [3/4] เขียน IP/รหัส ลง cfg ของเซิร์ฟเวอร์เดิม
%PS% "_เครื่องมือ\patch_cfg.ps1" -ServerDir "%SRVDIR%" -Ip "%SRVIP%" -Pw "%SAPW%"
if errorlevel 1 (echo  [X] แก้ cfg ไม่สำเร็จ & pause & exit /b 1)

echo.
echo  [4/4] เปิดเซิร์ฟเวอร์ 4 ตัว + กดปุ่ม Start/Connect ให้เอง
%PS% "_เครื่องมือ\start_original.ps1" -ServerDir "%SRVDIR%" -Ip "%SRVIP%"
set "RC=%ERRORLEVEL%"
echo.
if "%RC%"=="0" (
    echo =====================================================================
    echo   ครบ 4 ตัว - เปิด client ได้เลย
    echo   client: ดับเบิลคลิก MiniA.exe ในโฟลเดอร์ game-server
    echo =====================================================================
) else (
    echo =====================================================================
    echo   ยังไม่ครบ - ดูข้อความด้านบน หรือ _บันทึก_เปิดเซิร์ฟเวอร์.txt
    echo   ฐานข้อมูล: restore Database\*.bak เป็น RanUser/RanGame1/RanLog/RanShop
    echo =====================================================================
)
echo.
pause
