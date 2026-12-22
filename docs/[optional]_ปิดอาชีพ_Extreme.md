# [Optional] ปิดอาชีพ Extreme ให้เป็น EP1 แท้

> ✅ **ชั้นที่ 1 ทำในแพ็กแล้ว (ไม่ต้อง build):** ตั้ง `wMAX_EXTREME_LEVEL = 1` ใน `default.charclass` → ตัวละคร Extreme ที่สร้างได้จะ**ตันเลเวล 1 ทันที ใช้เล่นไม่ได้จริง** (ฟังก์ชันเลเวลอัพของ Extreme อ่านค่านี้ตรง ๆ ที่ `GLCharMsg.cpp:1897`)
> ชั้นที่ 2 (ด้านล่าง) = เอาเมนู/การสร้างออกจากเกมจริง ๆ ต้อง build โค้ด

EP1 ยุคแรกไม่มีอาชีพ Extreme — config ปิดไม่ได้ ต้องแก้โค้ดนิดเดียว (แค่บล็อกตอนสร้างตัวละคร แล้ว build ใหม่)

แก้ **2 ไฟล์** ในซอสโคด (`ซอสโคด.zip`) แล้ว build **Release** เท่านั้น (ตามไฟล์ "บิ้วซอสโคด เลือก Release เท่านั้น.txt")

> สร้างไว้ในไฟล์โค้ดเดิมมีที่รองรับพอดี: ตอนสร้างตัวละครเซิร์ฟรับ `nIndex` (0–9) แล้วอาชีพ Extreme คือ index 4 (ชาย) และ 5 (หญิง)

---

## ไฟล์ที่ 1 — `netserverLib/s_CAgentServerMsg.cpp`

หาฟังก์ชัน `CAgentServer::MsgCreateCharacter` (ราวบรรทัด 1059) แล้วหาชุดนี้:

```cpp
	// ĳ���� �ε��� ����, ĳ���� ���� �� ����.
	if (nIndex < 0 || nIndex >= GLCI_NUM_NEWSEX )	
	{
		nChaNum = -1; // ĳ���� ����
		nncfd.nResult = EM_CHA_NEW_FB_SUB_LENGTH; // ���ڼ� ����
		SendClient(dwClient, &nncfd);
		return;
	}	
```

วางโค้ดนี้ **ต่อท้ายพอดี** (หลัง `}` ของ if ข้างบน):

```cpp
	// [EP1 PATCH] EP1 has no Extreme class - block creation
	if ( nIndex == GLCI_EXTREME_M || nIndex == GLCI_EXTREME_W )
	{
		nChaNum = -1;
		nncfd.nResult = EM_CHA_NEW_FB_SUB_MAX;
		SendClient(dwClient, &nncfd);
		return;
	}
```

## ไฟล์ที่ 2 — `netserverLib/s_CGameServer.cpp`

หาฟังก์ชัน `CGameServer::MsgCreateCharacter` (ราวบรรทัด 965) แล้วหาบรรทัด:

```cpp
	nIndex = nnc->nIndex;
	if (nIndex < 0 || nIndex >= GLCI_NUM )	return;
```

วางโค้ดนี้ **ต่อจากบรรทัดพวกนั้น**:

```cpp
	// [EP1 PATCH] EP1 has no Extreme class - block creation
	if ( nIndex == GLCI_EXTREME_M || nIndex == GLCI_EXTREME_W )	return;
```

---

## Build แล้วนำไปใช้

1. เปิด `ep7.sln` → ตั้ง configuration เป็น **Release** → Build Solution (หรือ build เฉพาะโปรเจกต์ที่เกี่ยวกับ Agent/Field server)
2. เอา exe ที่ได้ไปวางทับตัวเดิมในโฟลเดอร์เซิร์ฟ (`[3]SvrAgent.exe` ฯลฯ — ตามตัวไหนที่ build ออกมาแตะ)
3. ทดสอบ: หน้าสร้างตัวละคร (ถ้า UI ยังโชว์ปุ่ม Extreme ให้กดได้ แต่เมื่อกดสร้างเซิร์ฟจะ**ปฏิเสธทิ้ง** — ยังไงก็สร้างไม่ได้แล้ว)

> อยากซ่อนปุ่มตอนเลือกด้วยก็แก้หน้า create character ฝั่ง client (DxLobyStage / CreateCharPage) เพิ่มได้ แต่ไม่จำเป็น — เซิร์ฟบล็อกแล้วปลอดภัยพอ
