@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo ============================================================
echo   เริ่มเซิร์ฟเวอร์ Ran Online EP1 (4 ตัว ตามลำดับ)
echo ============================================================
echo.
if not exist "cfg\[1]SvrSession.ini" (echo [X] ไม่พบ cfg -- แตกไฟล์ไม่ครบ & pause & exit /b 1)
findstr /c:"YOUR_SERVER_IP" cfg\*.ini >nul 2>&1
if not errorlevel 1 (
  echo [!] ยังไม่ได้ตั้งค่า IP/รหัสผ่าน -- รัน 1_ตั้งค่า_IP_และรหัส.bat ก่อน
  echo.
)

echo [1/4] Session Server  (service 3000 / control 2001)
start "SvrSession" "[1]SvrSession.exe"
timeout /t 3 >nul
echo [2/4] Field Server    (service 3004 / control 2008)
start "SvrField" "[2]SvrField.exe"
timeout /t 3 >nul
echo [3/4] Agent Server    (service 3003 / control 2003)
start "SvrAgent" "[3]SvrAgent.exe"
timeout /t 3 >nul
echo [4/4] Login Server    (service 8123 / control 2002)
start "SvrLogin" "[4]SvrLogin.exe"
timeout /t 2 >nul

echo.
echo เปิดครบ 4 ตัวแล้ว -- client เชื่อมที่ IP เดียวกัน พอร์ต 8123
echo ปิดทั้งหมด: ดับเบิลคลิก 3_หยุดเซิร์ฟเวอร์.bat
echo ถ้าตัวไหนเด้งปิด ให้ดูโฟลเดอร์ Logs\ หรือรันตัวนั้นเดี่ยว ๆ เพื่อดู error
pause
