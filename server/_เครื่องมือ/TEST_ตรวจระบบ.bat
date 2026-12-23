@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0.."
title ตรวจระบบก่อนรัน - Ran Online EP1
set "OK=0"
set "BAD=0"
echo ================================================================
echo    ตรวจระบบเซิร์ฟเวอร์ Ran Online EP1   (ไม่เปิดเซิร์ฟเวอร์)
echo ================================================================
echo.
echo [1] ไฟล์โปรแกรม
for %%f in ("[1]SvrSession.exe" "[2]SvrField.exe" "[3]SvrAgent.exe" "[4]SvrLogin.exe" "BugTrap.dll") do (
    if exist "%%~f" (echo    OK  %%~f  %%~zf ไบต์ & set /a OK+=1) else (echo    !!  ไม่พบ %%~f & set /a BAD+=1)
)
echo.
echo [2] cfg
if exist "cfg\[1]SvrSession.ini" (
    findstr /c:"YOUR_SERVER_IP" cfg\*.ini >nul 2>&1
    if errorlevel 1 (echo    OK  ตั้งค่า IP/รหัสแล้ว & set /a OK+=1) else (echo    !!  ยังมีค่า YOUR_SERVER_IP/YOUR_DB_PASSWORD - ต้องรัน RUN_EP1.bat ก่อน & set /a BAD+=1)
) else (echo    !!  ไม่พบ cfg\ - แตกไฟล์ไม่ครบ & set /a BAD+=1)
echo.
echo [2.5] DLL ที่ .exe เรียกใช้ - ขาดตัวเดียว = เปิดไม่ขึ้น
for %%f in (mfc71.dll msvcp71.dll msvcr71.dll d3dx9_26.dll tbb.dll dbghelp.dll) do (
    if exist "%%f" (echo    OK  %%~f & set /a OK+=1) else (echo    !!  ไม่พบ %%~f - เซิร์ฟเวอร์จะเปิดไม่ขึ้น & set /a BAD+=1)
)
if exist "%WINDIR%\System32\d3dxof.dll" (echo    OK  d3dxof.dll มีใน Windows & set /a OK+=1) else (echo    !!  ไม่มี d3dxof.dll - ติดตั้ง DirectX 9.0c ^(June 2010^) & set /a BAD+=1)
echo.
echo [3] data
for %%f in ("data\glogic\glogic.rcc" "data\glogic\level.rcc" "data\glogic\npctalk\npctalk.rcc" "data\glogic\quest\quest.rcc" "data\glogicserver\glogicserver.rcc" "data\animation\animation.rcc" "data\effect\effect.rcc" "data\effect\char\effectchar.rcc" "data\skinobject\skinobject.rcc") do (
    if exist "%%~f" (echo    OK  %%~f & set /a OK+=1) else (echo    !!  ไม่พบ %%~f & set /a BAD+=1)
)
if exist "data\map\w_city_01.wld" (echo    OK  data\map เชื่อมกับ client แล้ว & set /a OK+=1) else (echo    ..  data\map ยังไม่เชื่อม - RUN_EP1.bat จะเชื่อมให้)
echo.
echo [4] ฐานข้อมูล (ต้อง restore เองครั้งเดียว)
set "DBN=0"
for %%f in (Database\RanUser.bak Database\RanGame1.bak Database\RanLog.bak Database\RanShop.bak) do (
    if exist "%%f" set /a DBN+=1
)
if %DBN%==4 (echo    OK  มีไฟล์ .bak ครบ 4 ตัว & set /a OK+=1) else (echo    !!  มี .bak แค่ %DBN%/4 & set /a BAD+=1)
echo.
echo [5] พอร์ต (ถ้า BUSY = มีอะไรใช้อยู่ ต้องปิดก่อน)
for %%p in (3000 3004 3003 8123) do (
    netstat -ano | findstr /r /c:":%%p .*LISTENING" >nul 2>&1
    if errorlevel 1 (echo    OK  พอร์ต %%p ว่าง) else (echo    !!  พอร์ต %%p มีคนใช้อยู่ ^(เซิร์ฟเวอร์เก่ายังเปิด?^) & set /a BAD+=1)
)
echo.
echo [6] SQL Server
netstat -ano | findstr /r /c:":1433 .*LISTENING" >nul 2>&1
if errorlevel 1 (echo    !!  ไม่พบพอร์ต 1433 - SQL ยังไม่เปิด หรือใช้ dynamic port ^(ยังรันได้ ถ้า instance ตั้งไว้แบบอื่น^)) else (echo    OK  SQL Server ฟังพอร์ต 1433)
echo.
echo ================================================================
echo    สรุป: ผ่าน %OK%   มีปัญหา %BAD%
echo    ถ้าทุกอย่าง OK ให้ดับเบิลคลิก RUN_EP1.bat
echo ================================================================
pause
