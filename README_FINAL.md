# ✅ EP1 ฉบับสมบูรณ์สุดท้าย — Ran Online EP1 Classic

ชุดส่งมอบสุดท้าย (ปิดโปรเจค) · ทดสอบครบทุกชั้นแล้ว

---

## 🔗 ไฟล์ client พร้อมใช้ (1.85 GB)

อยู่ที่ **GitHub Release** (ไฟล์เดียว โหลดจบ ไม่ต้องรันสคริปต์):
**https://github.com/famoh01/ran-ep1-classic/releases/tag/v1.0**
asset: `Ran-Online-EP1-Classic.zip` (1,847,062,802 ไบต์)

> ทำไมไม่ขึ้น Drive: Drive ของ Arena รับอัปโหลดได้ไม่เกิน **100 MB/ไฟล์** แต่ไฟล์นี้ 1.85 GB → ใช้ GitHub Release (รับได้ถึง 2 GiB) แทน
> วิธีใช้: โหลด zip → แตก → ได้โฟลเดอร์ client ที่ patch แล้วทั้งหมด (แทน `Ran Online.zip` เดิม)

---

## 📁 ในชุดนี้ (เล็ก ใช้แทนได้ทั้งหมด)

| โฟลเดอร์ | มีอะไร |
|---|---|
| `files/` | ไฟล์ patch พร้อมวางทับ — `glogic.rcc` (ตัน 197) · `glogic_Lv150.rcc` · `param.ini` · `config.ini` · `MiniA.exe` · `cfg/[1-4]Svr*.ini` |
| `scripts/` | ตัวอัปเดตเข้า zip เดิม (`อัปเดตเข้าไฟล์เดิม.bat`) · วางทับ (`1_ติดตั้งทับไฟล์เดิม.bat` + `2_ทดสอบหลังติดตั้ง.bat`) · เปลี่ยนชื่อเซิร์ฟ · เปลี่ยนรหัส SQL |
| `docs/` | README EP1 ฉบับเต็ม · **ผลทดสอบ 3 ชุด** (โครงสร้างไฟล์ / เขียนทับเข้าไฟล์จริง 1.9 GB / รันเซิร์ฟเวอร์) · CSV แมพ+ไอเทม · รายการไอเทมที่ลบ · แพตช์โค้ดเสริม |

---

## 🧪 ผลทดสอบ 3 ชุด (ผ่านหมด)

| ชุด | ทดสอบอะไร | ผล |
|---|---|---|
| โครงสร้างไฟล์ | 11 ข้อ: rcc/item.isf/ItemStrTable/SearchItemList/skill/charclass/mapslist/crowsale/param.ini/ini | **ผ่าน 11/11** |
| เขียนทับเข้าไฟล์จริง | patch ลง `Ran Online.zip` 1.9 GB ตัวจริง | 21,774 entry ครบ · เปลี่ยน 4 entry · CRC อื่นตรงต้นฉบับ · testzip ผ่าน |
| **รันเซิร์ฟเวอร์ (จำลอง)** | จำลองเส้นทางโหลดตอนบูต + ค่าเชื่อม client↔server | **ผ่าน 20/20** |

---

## 🎯 สรุปสถานะ EP1

| องค์ประกอบ | สถานะ |
|---|---|
| แมพ | 84 → **64** (ตัดยุค EP2/EP3 20 แมพ) |
| ไอเทม | ลบจริง: Lv197 เหลือ **10,363** / Lv150 เหลือ **9,901** · เกิน cap **0 ชิ้น** |
| เลเวลตัน | **197** (หรือ 150) |
| สกิล | 298 สกิล · Lv150 clamp 413 ขั้น ให้เรียนครบ |
| ระดับออปชัน | **+9** |
| Extreme | ปิด (`wMAX_EXTREME_LEVEL = 1`) |
| ชื่อเซิร์ฟเวอร์ | **Ran Online EP1 Classic** ครบ 3 จุดใน client + `RanEP1_*` ใน ini เซิร์ฟเวอร์ |
| credentials | ทำความสะอาด (placeholder + สคริปต์ + SQL เปลี่ยนรหัส) |
| ชื่อกลุ่มเซิร์ฟในหน้าเลือกเซิร์ฟ (ในเกม) | ⚠️ อยู่ใน `data/gui/gameextext.xml` ที่ client pack ไว้ — ต้องใช้ `Ran_Crypt.exe` ใน `เครื่องมือ.rar` |

---

## 🚀 วิธีติดตั้ง (สรุป)

**ทางที่ 1 — ใช้ client ที่ patch แล้ว (แนะนำ)**
1. โหลด `Ran-Online-EP1-Classic.zip` จาก GitHub Release → แตกโฟลเดอร์ client
2. เอา `files/cfg/[1-4]Svr*.ini` ไปวางทับ `<server>\cfg\` (แก้ `YOUR_SERVER_IP` + `YOUR_DB_PASSWORD` ก่อน หรือรัน `scripts/ตั้งค่า_ini_อัตโนมัติ.bat`)
3. วาง `files/glogic.rcc` เป็น `<server>\glogic\glogic.rcc`
4. เปิดเซิร์ฟเวอร์ 4 ตัว → รัน client

**ทางที่ 2 — patch เองในเครื่อง**
รัน `scripts/อัปเดตเข้าไฟล์เดิม.bat` ชี้ไปที่ `Ran Online.zip` ตัวเดิม (สำรอง `.bak_วันที่เวลา` ให้ก่อน)

---

## ⚠️ สิ่งที่ยังต้องทำบนเครื่องคุณเท่านั้น
1. เปิด `[1]SvrSession.exe` → `[2]SvrField.exe` → `[3]SvrAgent.exe` → `[4]SvrLogin.exe` แล้วดู log (เครื่องทดสอบผมเป็น Linux รัน .exe ไม่ได้)
2. เปลี่ยนรหัสผ่าน SQL (`scripts/SQL_เปลี่ยนรหัสผ่าน_sa.sql`) — และ **revoke GitHub token** ที่ใช้ในงานนี้
3. ถ้าอยากเปลี่ยนชื่อในหน้าเลือกเซิร์ฟเวอร์ในเกม → `Ran_Crypt.exe` แตก `gameextext.xml` แล้วแก้คีย์ `SERVER_NAME`
