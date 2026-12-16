# Mac Cleanup (ชุดจัดไฟล์ครั้งเดียว ที่มาของ TidyBox)

> ชุดนี้ใช้จัดเครื่องจริงไปแล้วครั้งหนึ่งเมื่อ 14 ธ.ค. 2026 แล้วย้อนกลับทั้งหมดตามที่เจ้าของขอ
> เก็บไว้เป็นต้นแบบของกฎใน TidyBox และเผื่อใครอยากใช้ organize-tool แทน
> รูปแบบ `moves.tsv`: คอลัมน์ `from`, `to`, `why`, `files`, `size_mb`, `last_changed` (path นับจาก home)


ไฟล์ในโฟลเดอร์นี้

| ไฟล์ | ใช้ทำอะไร |
|---|---|
| `moves.tsv` | รายการย้ายไฟล์รอบแรก (ย้ายจากไหน ไปไหน เพราะอะไร) **ไม่ได้อยู่ใน repo นี้** เพราะมีชื่อไฟล์จริงบนเครื่อง ตัวจริงอยู่ที่ `~/Documents/Mac Cleanup` บน Mac ของเจ้าของ |
| `apply-cleanup.sh` | ย้ายไฟล์ตาม moves.tsv ไม่ลบอะไรเลย |
| `undo-cleanup.sh` | ย้ายทุกอย่างกลับที่เดิม |
| `organize-mac.yaml` | กฎให้ organize-tool จัด Downloads กับ Desktop อัตโนมัติ |

## 1. จัดรอบแรก (ครั้งเดียว)

เปิด Terminal แล้วรัน

```bash
cd ~/Documents/Mac\ Cleanup    # หรือโฟลเดอร์ที่มี moves.tsv
bash apply-cleanup.sh            # ดูก่อน ยังไม่ย้ายอะไร
bash apply-cleanup.sh --apply    # ย้ายจริง
```

- ปิด VS Code, Terminal อื่น ๆ และแอปที่เปิดโฟลเดอร์บน Desktop อยู่ก่อน
- ถ้า macOS ถามว่าให้ Terminal เข้า Desktop, Documents หรือ Downloads ได้ไหม ให้กด Allow
- เสร็จแล้วเปิด `~/Downloads/_Trash review` ดูคร่าว ๆ แล้วเลือกทั้งหมด กด Cmd+Delete (ไปถังขยะ ยังกู้คืนได้)
- อยากย้ายกลับ: `bash undo-cleanup.sh`

## 2. ติดตั้ง organize-tool (open source)

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh      # ข้ามได้ถ้ามี uv แล้ว
~/.local/bin/uv tool install organize-tool
```

ลองดูก่อนว่ากฎจะย้ายอะไร แล้วค่อยรันจริง

```bash
~/.local/bin/organize sim ~/Documents/Mac\ Cleanup/organize-mac.yaml
~/.local/bin/organize run ~/Documents/Mac\ Cleanup/organize-mac.yaml
```

## 3. ให้รันเองอัตโนมัติ (Shortcuts บน macOS Tahoe)

1. Shortcuts > Settings > Advanced > เปิด **Allow Running Scripts**
2. สร้าง shortcut ชื่อ **Tidy Mac** ใส่ action **Run Shell Script** ข้อความนี้
   ```bash
   ~/.local/bin/organize run "$HOME/Documents/Mac Cleanup/organize-mac.yaml"
   ```
3. แท็บ Automation > + > **Folder** > เลือก Downloads, ติ๊ก Added และ Ignore subfolders, เลือก Run Immediately > ใช้ shortcut Tidy Mac
4. เพิ่มอีกอันแบบ **Time of Day** ทุกวัน เวลาไหนก็ได้ > ใช้ Tidy Mac (กฎ 7 วัน กับ 30 วัน ต้องมีตัวนี้ เพราะไม่มีไฟล์ใหม่เข้ามาก็ไม่ทำงาน)
5. กด Run shortcut เองครั้งแรก 1 ครั้ง ถ้ามีถามสิทธิ์เข้าโฟลเดอร์ให้กด Allow

## 4. ภาพหน้าจอไม่ลง Desktop อีก

กด Cmd+Shift+5 > Options > Other Location... > เลือก Pictures/Screenshots

## กฎที่ทำงานอัตโนมัติ

- ไฟล์ใหม่ใน Downloads แยกเข้า Images, Documents, Archives, Videos, Audio, Installers, Other
- ไฟล์ .dmg/.pkg ที่โหลดมาเกิน 7 วัน ไปถังขยะ
- ไฟล์ที่โหลดซ้ำ (เนื้อหาเหมือนกันเป๊ะ) ไปถังขยะ เก็บตัวที่โหลดก่อนไว้
- ไฟล์และโฟลเดอร์ที่อยู่ใน Downloads เกิน 30 วัน ไป `_To Decide`
- ภาพหน้าจอบน Desktop ไป Pictures/Screenshots, ไฟล์อื่นที่วางบน Desktop เกิน 3 วัน ไป Downloads
- ไม่แตะไฟล์ที่ยังโหลดไม่เสร็จ ไฟล์ซ่อน และ google-cloud-sdk

## ทุกวันศุกร์ 10 นาที

เปิด `~/Downloads/_To Decide` แล้วย้ายแต่ละอย่างไปที่ใดที่หนึ่ง

- `Documents/01 Current work` งานที่ทำอยู่
- `Documents/02 Ongoing` เงิน บ้าน สุขภาพ เอกสารราชการ
- `Documents/03 Reference` คู่มือ บทความ template
- `Documents/04 Archive` งานที่จบแล้ว
- หรือถังขยะ

## หาไฟล์ซ้ำทั้งเครื่อง (ทำปีละ 2-3 ครั้ง)

Czkawka (open source): https://github.com/qarmin/czkawka/releases
เลือกตัวที่ซ้ำแล้วให้ย้ายไปถังขยะ ไม่ต้องลบถาวร
