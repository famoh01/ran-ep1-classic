# EP1 Server — เซิร์ฟเวอร์ Ran Online EP1 (คลิกเดียว)

> **ดับเบิลคลิก `RUN_EP1.bat` ไฟล์เดียว** → ตั้งค่าครั้งแรกครั้งเดียว → เซิร์ฟเวอร์ 4 ตัวขึ้นครบ → เกมเปิดเอง
> ไฟล์ทั้งหมดเข้ากับ `Ran Online EP1 (client พร้อมเล่น).zip` (cap 197 / แมพ 64 / ชื่อเซิร์ฟ RanEP1_*)

---

## ⚡ เริ่มยังไง (2 ครั้งแรกเท่านั้นที่ต้องเตรียม)

**ครั้งเดียว: restore ฐานข้อมูล** — เปิด SQL Server Management Studio → Restore 4 ไฟล์ใน `Database\`
เป็นชื่อ `RanUser` · `RanGame1` · `RanLog` · `RanShop` (วิธีละเอียดดู `Database\รันใส่RanUser.txt`)

**จากนั้น: ดับเบิลคลิก `RUN_EP1.bat`** ตัวเดียวจบ
| ขั้น | มันทำให้อัตโนมัติ |
|---|---|
| 1 | หาโฟลเดอร์ client เอง (ถ้าไม่เจอถามครั้งเดียว จำไว้ให้) |
| 2 | ถาม IP + รหัส `sa` **ครั้งแรกครั้งเดียว** แล้วเขียนลง cfg ทั้ง 4 ไฟล์ + แก้ `param.ini` ฝั่ง client ให้ตรงกัน |
| 3 | สร้าง link `data\map` → `client\data\map` (แมพ 1.4 GB ไม่ต้องก๊อป) |
| 4 | เปิด Session → Field → Agent → Login **ตามลำดับ** และรอจนพอร์ตตอบจริง (3000 / 3004 / 3003 / 8123) |
| 5 | เปิดเกม (`MiniA.exe`) ให้เลย |

ถ้าตัวไหนไม่ขึ้น มันฟ้องเป็นภาษาไทยพร้อมสาเหตุที่พบบ่อย (ยังไม่ restore DB / รหัส sa ผิด / SQL ไม่เปิด)

## 📁 ข้างใน

| ที่ | คืออะไร |
|---|---|
| **`RUN_EP1.bat`** | ตัวคลิกเดียว (ใช้ตัวนี้ตัวเดียว) |
| `[1]SvrSession.exe` `[2]SvrField.exe` `[3]SvrAgent.exe` `[4]SvrLogin.exe` + `BugTrap.dll` | โปรแกรมเซิร์ฟเวอร์ 4 ตัว (PE x86 จริง) |
| `cfg/[1..4]Svr*.ini` | config ชื่อเซิร์ฟ `RanEP1_*` + พอร์ตครบ |
| `data/glogic/glogic.rcc` | **ตัวแพตช์ EP1 แล้ว** — ไอเทม 10,363 / cap 197 / `wGRADE_MAX` 9 / Extreme ปิด |
| `data/glogic/level.rcc` `npctalk` `quest` · `data/animation` `effect` `skinobject` · `data/glogicserver` | ข้อมูลที่ `.exe` ขอ (ตรวจจาก strings ในตัว exe แล้ว) |
| `data/map` | ⛔ ไม่ได้ใส่ในชุด — `RUN_EP1.bat` link ไป `client\data\map` ให้ (ประหยัด 1.4 GB) |
| `Database/*.bak` + `*.txt` `*.sql` | ฐานข้อมูล 4 ตัว (ชุดล่าสุด 2021) + สคริปต์/วิธีของเดิม |
| `ผลทดสอบเซิร์ฟเวอร์.txt` | ผลตรวจ 57 ข้อ (PASS 57 / FAIL 0) |
| `_เครื่องมือ/` | `TEST_ตรวจระบบ.bat` (ตรวจก่อนรัน) · `2_เริ่มเซิร์ฟเวอร์.bat` / `3_หยุดเซิร์ฟเวอร์.bat` (แยกทีละตัว) · `1_ตั้งค่า_IP_และรหัส.bat` · `apply_cfg.ps1` `waitport.ps1` `set_client_ip.ps1` |

## 🔌 พอร์ต

| โปรแกรม | service | control |
|---|---|---|
| `[1]SvrSession` | **3000** | 2001 |
| `[2]SvrField` | **3004** | 2008 |
| `[3]SvrAgent` | **3003** | 2003 |
| `[4]SvrLogin` | **8123** (client ต่อพอร์ตนี้) | 2002 |

---

## ✅ ทดสอบมาแล้วอะไร / ยังทดสอบอะไรไม่ได้

**ทดสอบแล้ว (57 ข้อ ผ่านหมด)**
- `.exe` ทั้ง 4 + `BugTrap.dll` เป็น PE x86 32-bit จริง · ขนาดถูก
- ไฟล์ข้อมูลที่ `.exe` ขอ (ได้จาก strings ในตัว exe: `\Data\GLogic\`, `\Data\GLogicServer\`, `GLogic.rcc`, `Level.rcc`, `NpcTalk\NpcTalk.rcc`, `Quest\Quest.rcc`, `Animation.rcc`, `Effect.rcc`, `EffectChar.rcc`, `SkinObject.rcc`) → **มีครบในชุด**
- `mapslist.ini` / `period.ini` / `AutoLevelSet.ini` / `ItemMix.ini` อยู่ใน rcc — ไม่ต้องมีไฟล์แยก (ตรวจแล้วว่ามีจริง)
- rcc ทุกไฟล์เปิดได้ (`zipfile testzip` ผ่าน 100%)
- ตรรกะแก้ cfg (จำลอง `apply_cfg.ps1` ทุกบรรทัด): แทนค่าได้ครบ, ไม่เหลือ `YOUR_SERVER_IP`, รันซ้ำไม่เพี้ยน, **`field_server ... 3004` ไม่หาย**
- การเข้ารหัส `param.ini`: คีย์ 31 ไบต์ + NUL = 32 (AES-256-ECB), header `u32LE=5`, แก้ IP → เข้ารหัส → ถอดกลับได้ค่าใหม่ถูก
- จำลอง chain บนพอร์ตจริง: Session 3000 / Field 3004 / Agent 3003 / Login 8123 เปิดพร้อมกันได้, Login→Session, Field→Session, Field→Agent, Agent→Session, Agent→Field, client→Login **เชื่อมได้ครบ**

**ทดสอบในเครื่องนี้ไม่ได้ (ต้องเครื่องคุณ)**
- รัน `.exe` จริง — เครื่องที่ผมใช้เป็น Linux ไม่มี Windows/MSSQL
- ต่อ SQL Server + restore DB จริง
- เข้าเกมจริง → แนะนำให้รัน `_เครื่องมือ\TEST_ตรวจระบบ.bat` ก่อน (เช็คไฟล์/พอร์ต/SQL) แล้วค่อย `RUN_EP1.bat`

## ⚠️ เรื่องที่ต้องรู้
- `.exe` ในชุดนี้เป็น **ตัวเดิมของผู้ขาย (2021)** — ถ้าจะใช้แพตช์โค้ด (บล็อก Extreme + บล็อกดรอปของเกิน cap) ต้อง build จาก `ซอส EP7 (แพตช์ EP1 แล้ว).zip` ด้วย `build_Release.bat` บน Windows แล้วเอา exe มาวางทับ
- ถ้าแก้ IP เป็นวง LAN: `RUN_EP1.bat` แก้ `param.ini` ฝั่ง client ให้ด้วย · ถ้าไม่สำเร็จ เปิดเกมแล้วตั้ง IP ในหน้า login เอง
- อยากเปลี่ยน IP/รหัสใหม่ภายหลัง: ลบ `_ตั้งค่าเครื่องนี้.txt` แล้วรัน `RUN_EP1.bat` อีกครั้ง
