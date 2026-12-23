#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ran_tf_xml.py — ถอด/ใส่รหัสไฟล์ XML ของ client Ran Online (data/gui/*.xml)

ใช้เมื่อต้องการแก้ข้อความในเกมเอง เช่น ชื่อเซิร์ฟ, ข้อความแจ้งเตือน, ข้อความหน้า launcher

    python ran_tf_xml.py dec  gameextext.xml              -> gameextext.xml.dec  (อ่าน/แก้ด้วย Notepad++ ได้)
    python ran_tf_xml.py enc  gameextext.xml.dec          -> gameextext.xml.enc  (เอาวางทับใน data\\gui)

    python ran_tf_xml.py decdir  D:\\Ran\\data\\gui       (ถอดทุกไฟล์ในโฟลเดอร์)
    python ran_tf_xml.py encdir  D:\\Ran\\data\\gui       (ใส่กลับทุกไฟล์ที่ลงท้าย .dec)

หลักการ (ยืนยันจากการทดสอบกับไฟล์จริง 12 ไฟล์ใน data/gui):
    cipher byte = ((plain ^ 0x03) + 0x63) & 0xFF
    plain  byte = ((cipher - 0x63) & 0xFF) ^ 0x03
    เป็นการแปลงทีละไบต์ (ไม่ขึ้นกับตำแหน่ง) จึงถอด->ใส่กลับได้ไบต์ต่อไบต์ตรงเดิม 100%
    ไม่ต้องใช้ Ran_Crypt.exe อีก
"""
import sys, os, glob

XOR, ADD = 0x03, 0x63          # 0x63 = 99


def dec(data: bytes) -> bytes:
    return bytes((((b - ADD) & 0xFF) ^ XOR) for b in data)


def enc(data: bytes) -> bytes:
    return bytes((((b ^ XOR) + ADD) & 0xFF) for b in data)


def main(argv):
    if len(argv) < 3:
        print(__doc__)
        return 1
    cmd, path = argv[1].lower(), argv[2]

    if cmd in ("dec", "enc"):
        if not os.path.isfile(path):
            print("ไม่พบไฟล์:", path)
            return 1
        raw = open(path, "rb").read()
        out = dec(raw) if cmd == "dec" else enc(raw)
        dst = path + (".dec" if cmd == "dec" else ".enc")
        open(dst, "wb").write(out)
        print(f"{cmd}: {path} ({len(raw)} ไบต์) -> {dst} ({len(out)} ไบต์)")

    elif cmd in ("decdir", "encdir"):
        if not os.path.isdir(path):
            print("ไม่พบโฟลเดอร์:", path)
            return 1
        pat = "*.xml" if cmd == "decdir" else "*.dec"
        n = 0
        for f in sorted(glob.glob(os.path.join(path, pat))):
            raw = open(f, "rb").read()
            out = dec(raw) if cmd == "decdir" else enc(raw)
            dst = f + (".dec" if cmd == "decdir" else ".enc")
            open(dst, "wb").write(out)
            print(f"  {os.path.basename(f):24s} {len(raw):8d} -> {os.path.basename(dst)}")
            n += 1
        print(f"เสร็จ {n} ไฟล์")

    else:
        print(__doc__)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
