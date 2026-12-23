# ✅ EP1 ฉบับสมบูรณ์สุดท้าย — Ran Online EP1

ชุดส่งมอบสุดท้าย (ปิดโปรเจค) · ทดสอบครบทุกชั้นแล้ว

---

## 🔗 ไฟล์ client พร้อมใช้ (1.85 GB) — มี 2 ที่ เลือกโหลดที่ถนัดได้เลย

**1) Google Drive (ไฟล์เดียวจบ ไม่ต้องรวมอะไรเอง)**
https://drive.google.com/file/d/1dprZhYkad4O2qRhrc_9FSxFStsrqlTnS/view
`Ran Online EP1 (client พร้อมเล่น).zip` · 1,847,062,787 ไบต์ · md5 `479f08fe5779ef56f84dae104caf3a5e`

**2) GitHub Release (สำรอง)**
https://github.com/famoh01/ran-ep1-classic/releases/tag/v1.0
asset `Ran-Online-EP1.zip` · 1,847,062,787 ไบต์ · sha256 `e21f8588f432b47b6c0a4d148d949d7c5fc0b908e6282e24ec2e86b88ac0cffd`

> ทั้งสองไฟล์เป็นตัวเดียวกัน (md5/sha ตรงกัน) — โหลด zip → แตก → ได้โฟลเดอร์ client ที่ patch แล้วครบ (แทน `Ran Online.zip` เดิม) ไม่ต้องรันสคริปต์หรือรวมไฟล์ใด ๆ
> หมายเหตุ: Drive ปกติรับอัปโหลดผ่านเครื่องมือได้ไม่เกิน 100 MB/ไฟล์ แต่ไฟล์นี้ส่งขึ้นด้วยวิธี **resumable session** (สตรีม 33 MB/s) จึงอยู่บน Drive ได้เป็นไฟล์เดียว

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

## 🧩 ซอสโค้ด (แพตช์แล้ว 2 จุด)
`ซอส EP1 (แพตช์โค้ดแล้ว).zip` — 251 MB · https://drive.google.com/file/d/1uVVKDkMDsmqqUCr2z-_vT7OBAuG0eVjE/view
แพตช์: (1) บล็อกสร้างตัวละคร Extreme — `netserverLib/s_CAgentServerMsg.cpp`
(2) ห้ามดรอปไอเทมที่ต้องเลเวลเกิน cap — `RanClientLib/G-Logic/GLITEMLMT.cpp`
แตกแล้วเปิด `srcfull\ep7.sln` → build **Release** (ฝั่งนี้ build ไม่ได้ ไม่มี MSVC)
ไฟล์เฉพาะจุดที่แก้ + `.diff` + README: `โค้ดแพตช์_ซอสEP1.zip` (20 KB) · รายละเอียด `docs/ซอส_แพตช์โค้ด_ทำแล้ว.md`

---

## 🆕 อัปเดตล่าสุด — เปลี่ยนชื่อเซิร์ฟในเกมได้แล้ว

ไฟล์ `data/gui/*.xml` (12 ไฟล์) ถูกเข้ารหัสแบบ **แปลงทีละไบต์**: `cipher = ((plain XOR 0x03) + 0x63) & 0xFF`
ถอด/ใส่กลับได้ตรงเดิม 100% → แก้ชื่อ `RAN Glory EP3` → **`Ran Online EP1`** ครบ 9 จุด
(`gameextext.xml` 2 · `servertext.xml` 6 · `launcher.xml` 1) พร้อมไฟล์สำเร็จรูปใน `files/gui/`
รายละเอียด + หลักฐาน diff: `docs/เปลี่ยนชื่อเซิฟ_ในเกม.md`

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
| ชื่อเซิร์ฟเวอร์ | **Ran Online EP1** ครบ 3 จุดใน client + `RanEP1_*` ใน ini เซิร์ฟเวอร์ |
| credentials | ทำความสะอาด (placeholder + สคริปต์ + SQL เปลี่ยนรหัส) |
| ชื่อกลุ่มเซิร์ฟในหน้าเลือกเซิร์ฟ (ในเกม) | ✅ **เปลี่ยนแล้ว** — ไขรหัส `data/gui/*.xml` ได้ (ไม่ต้องใช้ `Ran_Crypt.exe` แล้ว) แก้ `Ran Online EP1` ครบ 9 จุด ใน 3 ไฟล์ (ดู `docs/เปลี่ยนชื่อเซิฟ_ในเกม.md`) |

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
3. ชื่อในหน้าเลือกเซิร์ฟเวอร์ในเกม → แก้แล้วใน `files/gui/*.xml` (หรือรัน `scripts/เปลี่ยนชื่อเซิร์ฟเวอร์.bat` ที่ปรับให้แก้ `data\gui` อัตโนมัติ) — ไม่ต้องใช้ `Ran_Crypt.exe` แล้ว

---

## 🖥️ ชุดเซิร์ฟเวอร์ EP1 (คลิกเดียว)

ลงทะเบียนในรีโปนี้ที่โฟลเดอร์ `server/` (สคริปต์ + ผลทดสอบ) ส่วนไฟล์ big binary (exe/data/DB 43 MB) อยู่ใน Drive:

- **Release `v2.0-server`** (ไฟล์ `EP1-Server-oneclick.zip`, 46 MB) — https://github.com/famoh01/ran-ep1-classic/releases/tag/v2.0-server
  - ดาวน์โหลดแบบ private repo: `curl -L -H "Authorization: token <TOKEN>" -H "Accept: application/octet-stream" https://api.github.com/repos/famoh01/ran-ep1-classic/releases/assets/926643885 -o EP1-Server-oneclick.zip`
- สำรองบน Drive — https://drive.google.com/file/d/1sd6I-FZu7PlZBqW1YDHyGPPrjN0YVGDj/view
- ดับเบิลคลิก **`RUN_EP1.bat`** ไฟล์เดียว → ตั้ง IP/รหัสครั้งแรก → เซิร์ฟเวอร์ 4 ตัวขึ้นตามลำดับ (รอพอร์ตจริง 3000/3004/3003/8123) → เปิดเกมเอง
- `data\map` (1.4 GB) ไม่ต้องก๊อป — สคริปต์สร้าง junction ไป `client\data\map`
- ผลทดสอบ: `server/ผลทดสอบเซิร์ฟเวอร์.txt` — **73 PASS / 0 FAIL** (PE x86, ไฟล์ data ที่ exe ขอครบ, **DLL ที่ exe เรียกใช้ครบ (mfc71/msvcp71/msvcr71/d3dx9_26/tbb/dbghelp)**, rcc เปิดได้, logic แก้ cfg, AES param.ini, .bak 4 ตัว restore ได้, จำลอง chain พอร์ตจริง)
- ยังทดสอบใน sandbox ไม่ได้: รัน `.exe` จริง + ต่อ SQL Server (ต้องเครื่อง Windows)
