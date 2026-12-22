@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
echo ============================================================
echo  ตั้งค่า IP + รหัสผ่าน SQL ลงไฟล์ ini ทั้ง 4 ไฟล์
echo  (ไฟล์ในโฟลเดอร์ server_cfg ยังเป็นค่าหลอก YOUR_SERVER_IP / YOUR_DB_PASSWORD)
echo ============================================================
echo.
set /p SRV_IP=ใส่ IP เซิร์ฟเวอร์ของคุณ (เช่น 127.0.0.1 ถ้าเปิดเครื่องเดียว): 
set /p DB_PASS=ใส่รหัสผ่าน SQL ของ user sa (ที่คุณจะตั้งใหม่): 
echo.
if "%SRV_IP%"=="" goto :err
if "%DB_PASS%"=="" goto :err

for %%F in ("%~dp0server_cfg\*.ini") do (
    echo กำลังแก้: %%~nxF
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
      "$p='%%~fF'; $t=Get-Content -Raw -Encoding Default $p; $t=$t.Replace('YOUR_SERVER_IP','%SRV_IP%').Replace('YOUR_DB_PASSWORD','%DB_PASS%'); [IO.File]::WriteAllText($p,$t,[Text.Encoding]::GetEncoding(1252))"
)

echo.
echo ✅ แก้เสร็จแล้ว — ตรวจในโฟลเดอร์ server_cfg อีกครั้ง
echo    แล้วคัดลอกไฟล์ทั้ง 4 ไปทับในโฟลเดอร์ cfg ของเซิร์ฟเวอร์
echo.
pause
exit /b 0

:err
echo ❌ ยังไม่ได้ใส่ค่า — ยกเลิก
pause
exit /b 1
