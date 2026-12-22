-- ============================================================
--  เปลี่ยนรหัสผ่าน SQL ก่อนเปิดเซิร์ฟเวอร์ (ทำใน SSMS / sqlcmd บนเครื่องเซิร์ฟเวอร์)
--  เหตุผล: แพ็กต้นฉบับมี user sa + รหัสผ่านเดิมฝังมาใน ini ทุกคนที่โหลดแพ็กจะรู้รหัสนั้น
-- ============================================================

-- 1) เปลี่ยนรหัสผ่าน sa (แก้ข้อความในเครื่องหมายคำพูดเป็นรหัสของคุณ)
ALTER LOGIN sa WITH PASSWORD = N'เปลี่ยนรหัสใหม่ตรงนี้_ยาวๆ_มีตัวเลขด้วย';

-- 2) (แนะนำ) สร้าง user เฉพาะสำหรับเกม แทนการใช้ sa
USE master;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'ran_game')
    CREATE LOGIN ran_game WITH PASSWORD = N'อีกรหัสหนึ่ง_สำหรับเกม', CHECK_POLICY = ON;
GO
USE RanUser;   ALTER USER ran_game WITH LOGIN = ran_game;   -- ถ้ายังไม่มี user ให้ CREATE USER ran_game FOR LOGIN ran_game;
GO
USE RanGame1;  ALTER USER ran_game WITH LOGIN = ran_game;
GO
USE RanLog;    ALTER USER ran_game WITH LOGIN = ran_game;
GO
USE RanShop;   ALTER USER ran_game WITH LOGIN = ran_game;   -- ถ้ามีฐาน shop
GO
-- ให้สิทธิ์ที่จำเป็น (อ่าน/เขียน/execute) — ตัวอย่างแบบกว้างสำหรับ db_game
EXEC sp_addrolemember 'db_owner', 'ran_game';   -- ในแต่ละฐานข้างบน
GO
-- แล้วแก้ไฟล์ ini ให้ใช้ ran_game / รหัสใหม่แทน sa (หรือรัน ตั้งค่า_ini_อัตโนมัติ.bat)

-- 3) (ทางเลือก) ปิดการล็อกอิน sa ทั้งหมด ถ้าไม่ใช้
-- ALTER LOGIN sa DISABLE;
-- ALTER LOGIN sa WITH CHECK_POLICY = ON;

-- ============================================================
--  อย่าลืมตั้ง Windows Firewall ปิดพอร์ต 1433 จากภายนอก
--  เปิดเฉพาะพอร์ตเกมที่ต้องใช้ (3000 session / 3004 field / 2008 control / ตาม ini)
-- ============================================================
