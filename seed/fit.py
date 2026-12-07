#!/usr/bin/env python3
"""Ürün fotoğrafını katalog ölçüsüne (4:3, 1280×960) getirir ve -thumb sürümünü de yazar.
kullanım: python3 seed/fit.py <girdi> <çıktı.jpg> [--mode auto|pad|crop] [--focus x,y] [--margin 0.06]
 auto : kenarlar düz ve açık renkse (stüdyo zemini) ürünü kırpmadan aynı renkle doldurur (pad); değilse ortadan kırpar (crop)
 pad  : her zaman doldur · crop: her zaman kırp · --focus 0.5,0.4 kırpma merkezini (0–1) kaydırır
Çıktının yanına <ad>-thumb.jpg (uzun kenar 360) yazılır. Son satırda seçilen kip ve zemin rengi basılır."""
import sys
from PIL import Image, ImageOps, ImageStat

args = sys.argv[1:]
def opt(name, dflt):
    return args[args.index(name) + 1] if name in args else dflt
pos = [a for i, a in enumerate(args) if not a.startswith("--") and not (i > 0 and args[i - 1].startswith("--"))]
src, out = pos[0], pos[1]
mode, margin = opt("--mode", "auto"), float(opt("--margin", "0.06"))
fx, fy = (float(v) for v in opt("--focus", "0.5,0.5").split(","))
W, H = 1280, 960

im = ImageOps.exif_transpose(Image.open(src)).convert("RGB")
w, h = im.size
b = max(4, min(w, h) // 50)
strips = [im.crop((0, 0, w, b)), im.crop((0, h - b, w, h)), im.crop((0, 0, b, h)), im.crop((w - b, 0, w, h))]
means = [ImageStat.Stat(s).mean for s in strips]
devs = [max(ImageStat.Stat(s).stddev) for s in strips]
avg = tuple(round(sum(m[i] for m in means) / 4) for i in range(3))
spread = max(max(m[i] for m in means) - min(m[i] for m in means) for i in range(3))
plain = max(devs) < 14 and spread < 18 and sum(avg) / 3 > 200
if mode == "auto":
    mode = "pad" if plain else "crop"

if mode == "pad":
    iw, ih = int(W * (1 - 2 * margin)), int(H * (1 - 2 * margin))
    fit = im.copy()
    fit.thumbnail((iw, ih), Image.LANCZOS)
    canvas = Image.new("RGB", (W, H), avg)
    canvas.paste(fit, ((W - fit.width) // 2, (H - fit.height) // 2))
    res = canvas
else:
    target = W / H
    if w / h > target:
        cw, ch = int(h * target), h
    else:
        cw, ch = w, int(w / target)
    x0 = min(max(int(w * fx - cw / 2), 0), w - cw)
    y0 = min(max(int(h * fy - ch / 2), 0), h - ch)
    res = im.crop((x0, y0, x0 + cw, y0 + ch)).resize((W, H), Image.LANCZOS)

res.save(out, quality=86, optimize=True, progressive=True)
th = res.copy()
th.thumbnail((360, 360), Image.LANCZOS)
th.save(out.rsplit(".", 1)[0] + "-thumb.jpg", quality=78, optimize=True)
print(f"{mode} · zemin rgb{avg} · düz={plain} · kaynak {w}×{h} → {out}")
