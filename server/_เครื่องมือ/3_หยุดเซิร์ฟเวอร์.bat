@echo off
chcp 65001 >nul
echo ปิดเซิร์ฟเวอร์ทั้ง 4 ตัว...
for %%e in ("[1]SvrSession.exe" "[2]SvrField.exe" "[3]SvrAgent.exe" "[4]SvrLogin.exe") do (
  taskkill /f /im "%%~nxe" >nul 2>&1 && echo   ปิด %%~nxe
)
echo เสร็จ
timeout /t 2 >nul
