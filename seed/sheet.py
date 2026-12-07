#!/usr/bin/env python3
"""Önizleme klasöründeki görsellerden etiketli tek sayfa (kontak baskı) üretir.
kullanım: python3 seed/sheet.py <önizleme klasörü> <çıktı.jpg> [sütun=4]
Her karenin altında dosya adı (Pixabay id) yazar; adaylara tek görselle bakmak içindir."""
import sys, os
from PIL import Image, ImageDraw

src, out = sys.argv[1], sys.argv[2]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 4
files = sorted(f for f in os.listdir(src) if f.lower().endswith((".jpg", ".jpeg", ".png")))
if not files:
    sys.exit("klasör boş")
cell, label, pad = 300, 22, 6
rows = (len(files) + cols - 1) // cols
sheet = Image.new("RGB", (cols * (cell + pad) + pad, rows * (cell + label + pad) + pad), (40, 40, 40))
d = ImageDraw.Draw(sheet)
for i, f in enumerate(files):
    im = Image.open(os.path.join(src, f)).convert("RGB")
    im.thumbnail((cell, cell))
    x = pad + (i % cols) * (cell + pad)
    y = pad + (i // cols) * (cell + label + pad)
    sheet.paste(im, (x + (cell - im.width) // 2, y + (cell - im.height) // 2))
    d.text((x + 4, y + cell + 4), os.path.splitext(f)[0], fill=(255, 255, 255))
sheet.save(out, quality=82)
print(f"{len(files)} kare → {out} ({sheet.width}×{sheet.height})")
