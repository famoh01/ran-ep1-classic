@echo off
chcp 65001 >nul
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
title Ran Online EP1 - คลิกเดียว: เปิดเซิร์ฟเวอร์ + เข้าเกม
set "CONF=_ตั้งค่าเครื่องนี้.txt"
set "PS=powershell -NoProfile -ExecutionPolicy Bypass -File"

echo ================================================================
echo    Ran Online EP1   -   คลิกเดียว: เปิดเซิร์ฟเวอร์ + เข้าเกม
echo ================================================================
echo.

rem ---------- 0) ค่าที่บันทึกไว้ ----------
if exist "%CONF%" for /f "usebackq tokens=1,* delims==" %%a in ("%CONF%") do if not "%%a"=="" set "%%a=%%b"

rem ---------- 1) หา client ----------
if not defined CLIENT goto :find_client
if not exist "%CLIENT%\MiniA.exe" goto :find_client
goto :have_client
:find_client
set "CLIENT="
for %%d in ("%~dp0..\Ran Online EP1" "%~dp0..\Ran Online EP1 client" "%~dp0..\client" "%~dp0client" "%~dp0..\Ran Online") do (
    if not defined CLIENT if exist "%%~d\MiniA.exe" set "CLIENT=%%~d"
)
if defined CLIENT goto :have_client
echo  [i] ยังไม่พบโฟลเดอร์ client  ^(โฟลเดอร์ที่มีไฟล์ MiniA.exe^)
echo      คือโฟลเดอร์ที่แตกจาก "Ran Online EP1 (client พร้อมเล่น).zip"
echo.
set "CLIENT="
set /p CLIENT=  ลากโฟลเดอร์ client มาวางตรงนี้ แล้วกด Enter : 
if not defined CLIENT (echo  [X] ไม่ได้ใส่ค่า - ยกเลิก & pause & exit /b 1)
:have_client
set "CLIENT=%CLIENT:"=%"
for %%d in ("%CLIENT%") do set "CLIENT=%%~fd"
if not exist "%CLIENT%\MiniA.exe" (
    echo  [X] ไม่พบ MiniA.exe ใน: "%CLIENT%"
    pause & exit /b 1
)
echo  [1/5] client : %CLIENT%

rem ---------- 2) ตั้งค่า IP + รหัส SQL (ครั้งแรกครั้งเดียว) ----------
if exist "%CONF%" goto :apply_cfg
echo.
echo  [i] ตั้งค่าครั้งแรก (จำไว้ให้ ไม่ต้องกรอกอีก)
echo      เล่นเครื่องนี้เครื่องเดียว = กด Enter โลด ^(127.0.0.1^)
echo.
set "SRVIP="
set /p SRVIP=  IP เซิร์ฟเวอร์ [127.0.0.1] : 
if not defined SRVIP set "SRVIP=127.0.0.1"
set "SAPW="
set /p SAPW=  รหัสผ่าน sa ของ SQL Server : 
if not defined SAPW (echo  [X] ต้องใส่รหัส sa - ยกเลิก & pause & exit /b 1)
> "%CONF%" (
    echo SRVIP=%SRVIP%
    echo SAPW=%SAPW%
    echo CLIENT=%CLIENT%
)
:apply_cfg
echo  [2/5] เขียน IP/รหัส ลง cfg 4 ไฟล์ ...
%PS% "_เครื่องมือ\apply_cfg.ps1" -Ip "%SRVIP%" -Pw "%SAPW%"
if errorlevel 1 (echo  [X] แก้ cfg ไม่สำเร็จ & pause & exit /b 1)
if /i not "%SRVIP%"=="127.0.0.1" %PS% "_เครื่องมือ\set_client_ip.ps1" -ParamPath "%CLIENT%\param.ini" -Ip "%SRVIP%"

rem ---------- 3) เตรียม data (แมพ 1.4 GB link จาก client) ----------
echo  [3/5] ตรวจ DLL + data ...
set "MISSDLL="
for %%f in (mfc71.dll msvcp71.dll msvcr71.dll d3dx9_26.dll tbb.dll dbghelp.dll) do (
    if not exist "%%f" set "MISSDLL=!MISSDLL! %%f"
)
if defined MISSDLL (
    echo  [X] ขาด DLL ที่เซิร์ฟเวอร์ต้องใช้:!MISSDLL!
    echo      ^(DLL พวกนี้อยู่ในชุด zip - แตกไฟล์ให้ครบแล้ววางไว้ข้าง ๆ exe^)
    pause & exit /b 1
)
if not exist "d3dxof.dll" if not exist "%WINDIR%\System32\d3dxof.dll" (
    echo      [!] เครื่องนี้ไม่มี d3dxof.dll - SvrField/SvrAgent อาจเปิดไม่ขึ้น
    echo          แก้: ติดตั้ง DirectX 9.0c ^(June 2010^) จากเว็บ Microsoft 1 ครั้ง
)
if not exist "data\glogic\glogic.rcc" (
    echo  [X] ไม่พบ data\glogic\glogic.rcc - แตกไฟล์ชุดนี้ไม่ครบ
    pause & exit /b 1
)
if exist "data\map\w_city_01.wld" goto :map_ok
if exist "data\map" rmdir /s /q "data\map" >nul 2>&1
mklink /J "data\map" "%CLIENT%\data\map" >nul 2>&1
if exist "data\map\w_city_01.wld" (
    echo       data\map -^> client\data\map  ^(link ไม่กินเนื้อที่^)
) else (
    echo       [!] link data\map ไม่สำเร็จ - เข้าแมพอาจหลุด ให้รันแบบ Administrator 1 ครั้ง
)
:map_ok

rem ---------- 4) เปิดเซิร์ฟเวอร์ 4 ตัว ----------
echo  [4/5] เปิดเซิร์ฟเวอร์ 4 ตัว ...
call :startone "[1]SvrSession.exe" "Session" 3000
call :startone "[2]SvrField.exe"   "Field"   3004
call :startone "[3]SvrAgent.exe"   "Agent"   3003
call :startone "[4]SvrLogin.exe"   "Login"   8123

rem ---------- 5) เปิดเกม ----------
echo  [5/5] เปิดเกม ...
start "" /d "%CLIENT%" "%CLIENT%\MiniA.exe"
echo.
echo ================================================================
echo   ครบแล้ว - เข้าเกมได้เลย
echo   ปิดทั้งหมด: _เครื่องมือ\3_หยุดเซิร์ฟเวอร์.bat
echo   ถ้าเซิร์ฟเวอร์ตัวไหนเด้งปิด: ดูที่หน้าต่างนั้น หรือรัน _เครื่องมือ\TEST_ตรวจระบบ.bat
echo ================================================================
timeout /t 8 >nul
exit /b 0

rem ---------------------------------------------------------------
:startone
set "EXE=%~1"
set "NAME=%~2"
set "PORT=%~3"
if not exist "%EXE%" (echo       [X] ไม่พบ %EXE% & exit /b 1)
echo       -^> %NAME%  (%EXE%)
start "%NAME%" "%EXE%"
%PS% "_เครื่องมือ\waitport.ps1" -Ip "%SRVIP%" -Port %PORT% -TimeoutSec 15
if errorlevel 1 (
    echo       [!] %NAME% ไม่ตอบพอร์ต %PORT%
    echo           เช็ค: ^(1^) restore ฐานข้อมูลครบ 4 ตัวหรือยัง ^(2^) รหัส sa ถูกไหม ^(3^) SQL Server เปิดอยู่ไหม
) else (
    echo       OK  %NAME% พร้อม (พอร์ต %PORT%)
)
exit /b 0
