# [Optional · เกราะชั้น 2] บล็อกดรอปของเกินยุคที่ระดับโค้ด

ในแพ็กนี้ผมบล็อกด้วย **ข้อมูล** ไปแล้ว (zero `specID` ของไอเทมที่เกิน cap → ไม่ถูกสุ่มดรอปทั้งกระดาน) ซึ่งใช้ได้ทันทีโดยไม่ต้อง build

ถ้าอยากกันเหนียวแบบบูลเล็ตพรูฟ (ครอบทุกกรณี รวมไฟล์ `.genitem` ver 4 จำนวน 19 ไฟล์ที่ถอดรหัสไม่ได้ และตารางบอสทุกตัว) ให้เพิ่มโค้ด 3 บรรทัดนี้แล้ว build — ระบบจะไม่ยอมให้ของที่ต้องเลเวลเกิน cap หลุดออกมาจากมอนสเตอร์เลย

## จุดที่แก้ — `RanClientLib/G-Logic/GLITEMLMT.cpp`

ฟังก์ชัน `GLITEMLMT::DoCheckItemGen` (ราวบรรทัด 145) หน้าตาเดิม:

```cpp
bool GLITEMLMT::DoCheckItemGen ( const SNATIVEID &sNID, EMITEMGEN emTYPE /*=EMGEN_DEFAULT*/ )
{
	SITEM *pITEM = GLItemMan::GetInstance().GetItem ( sNID );
	if ( !pITEM )										return false;

	//	이벤트 아이템이 아닌 경우 갯수 제한 없음.
	if ( !pITEM->sBasicOp.IsEVENT() )	return true;
	...
```

แทรกหลังบรรทัด `if ( !pITEM ) ... return false;`:

```cpp
	//	[EP1 PATCH] ห้ามดรอปไอเทมที่ต้องเลเวลเกินเพดานของเซิร์ฟ
	{
		WORD wREQLV = pITEM->sBasicOp.wReqLevelDW;
		if ( pITEM->sBasicOp.wReqLevelUP > wREQLV )	wREQLV = pITEM->sBasicOp.wReqLevelUP;
		if ( wREQLV > GLCONST_CHAR::wMAX_LEVEL )	return false;
	}
```

> ค่านี้ผูกกับ `wMAX_LEVEL` ใน `default.charclass` อยู่แล้ว → เปลี่ยน cap ทีเดียว ระบบดรอปก็ขยับตามอัตโนมัติ (Lv150 / Lv197)

## ทำไมจุดนี้

ฟังก์ชันนี้ถูกเรียกจากทุกเส้นทางที่เกิดไอเทมจากมอนสเตอร์:
- `GLCrowGenerateReward.cpp` บรรทัด 318, 374, 404 (รางวัลมอนสเตอร์/ปาร์ตี้/เควสต์)
- `GLAgentServerMsg.cpp:334` (ไอเทมที่ Agent สั่งเกิด)

เพราะ `.genitem` ไม่ได้ระบุไอเทมตรง ๆ แต่ระบุ **หมวดไอเทม (specID)** → `GLItemMan::RendomGenSpecID()` สุ่มชิ้นในหมวด ถ้าไม่มี `ITEMID` ตรง ๆ เลย (ตรวจแล้ว: **0 ไฟล์ในทั้ง 283 ไฟล์ที่ใช้ ITEMID**) การบล็อกที่ตัวไอเทมจึงคุมได้หมดทุกตาราง รวมตารางที่อ่านไม่ได้

## Build

`ep7.sln` → **Release** → build โปรเจกต์ที่มี `GLITEMLMT.cpp` (RanClientLib ถูกใช้ร่วมทั้ง Agent/Field) → เอา exe ไปวางทับตัวเดิมในโฟลเดอร์เซิร์ฟเวอร์
