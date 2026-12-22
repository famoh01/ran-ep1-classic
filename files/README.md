# files/ — ไฟล์ที่ patch แล้ว (พร้อมใช้)

⚠️ **repo นี้ต้องเป็น private เท่านั้น** — ไฟล์ในโฟลเดอร์นี้เป็นไบนารีของเกม (ลิขสิทธิ์เจ้าของเกม) ห้ามเปิด repo เป็น public

| ไฟล์ | md5 | ใช้ทำอะไร |
|---|---|---|
| `glogic.rcc` | `caf41bac53ef9c6da8595af5bcec1584` | ข้อมูลเกม EP1 ตัน 197 (64 แมพ, 10,363 ไอเทม, +9, Extreme ปิด) |
| `glogic_Lv150.rcc` | `b4a5bc68cbe4187390f520b4da62592b` | ทางเลือกตัน 150 (สกิล clamp ให้เรียนครบ) |
| `param.ini` | `8d0d45eb242facb042fff7405663df73` | client ที่ `Title= Ran Online EP1 Classic` |
| `config.ini` | `7977603053f1a97c…` | launcher ที่ `title= Ran Online EP1 Classic` |
| `MiniA.exe` | `23a5bf7a790428b5…` | สตริงชื่อในตัวอัปเดตเปลี่ยนแล้ว (ขนาดเท่าเดิม) |
| `cfg/[1-4]Svr*.ini` | — | config เซิร์ฟเวอร์ ชื่อ `RanEP1_*` (IP/รหัสเป็น placeholder) |

## วิธีเอาไปใช้

**ทางที่ 1 (แนะนำ):** ใช้สคริปต์ใน `scripts/` — มันจะเขียนทับ *เข้าไปใน* `Ran Online.zip` ตัวเดิมให้อัตโนมัติ
**ทางที่ 2:** ก็อปไฟล์ใน `files/` ไปวางทับตำแหน่งจริงเอง
- `param.ini`, `config.ini`, `MiniA.exe` → `<client>\`
- `glogic.rcc` → `<client>\data\glogic\glogic.rcc` และ `<server>\glogic\glogic.rcc`
- `cfg\*.ini` → `<server>\cfg\` (แก้ IP/รหัสก่อนใช้)
