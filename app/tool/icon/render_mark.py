#!/usr/bin/env python3
"""Web marka işaretinden (web/public/brand/icon.svg) uygulama simgesi ana görüntülerini çizer.

Kullanım: python3 tool/icon/render_mark.py <svg> <çıkış klasörü>
Gereksinim: Pillow. Yeni logo çizmez: SVG'deki zemin dikdörtgeni + çentikli etiket yolunu
(yalnız mutlak M/H/V/L/Z komutları) aynen ölçekler; web PWA simgeleriyle aynı işaret.

Üretir:
  icon-1024.png      tam kare (iOS, Android klasik, Windows)
  icon-1024-mac.png  macOS: 824 px yuvarlatılmış kare, 100 px kenar boşluğu (Big Sur ızgarası)
  ../android/.../drawable/ic_launcher_foreground.xml + values/ic_launcher_background.xml
                     (Android 8+ uyarlanır simge; anydpi-v26 tanımı make_icons.py yazar)
"""
import os
import re
import sys
import xml.etree.ElementTree as ET

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SS = 4  # kenar yumuşatma için üst örnekleme


def parse(svg_path):
    tree = ET.parse(svg_path)
    root = tree.getroot()
    ns = {'s': 'http://www.w3.org/2000/svg'}
    vb = [float(v) for v in root.get('viewBox').split()]
    rect = root.find('s:rect', ns)
    path = root.find('s:path', ns)
    return vb[2], rect.get('fill'), path.get('d'), path.get('fill')


def polygon(d):
    pts, x, y = [], 0.0, 0.0
    for cmd, args in re.findall(r'([MHVLZ])([^MHVLZ]*)', d):
        nums = [float(n) for n in re.findall(r'-?\d+(?:\.\d+)?', args)]
        if cmd in 'ML':
            for i in range(0, len(nums), 2):
                x, y = nums[i], nums[i + 1]
                pts.append((x, y))
        elif cmd == 'H':
            for n in nums:
                x = n
                pts.append((x, y))
        elif cmd == 'V':
            for n in nums:
                y = n
                pts.append((x, y))
    return pts


def draw(size, bg, pts, fg, view, inset=0, radius=0.0):
    big = size * SS
    img = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    g = ImageDraw.Draw(img)
    side = (size - 2 * inset) * SS
    off = inset * SS
    g.rounded_rectangle([off, off, off + side - 1, off + side - 1], radius=radius * side, fill=bg)
    k = side / view
    g.polygon([(off + px * k, off + py * k) for px, py in pts], fill=fg)
    return img.resize((size, size), Image.LANCZOS)


def android_xml(view, bg, d, fg):
    res = os.path.join(ROOT, 'android/app/src/main/res')
    # 108 dp tuval; işaretin 512'lik tuvali ortadaki 72 dp'ye (görünür alan) oturur.
    pad = view / 4
    fg_xml = f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Üretildi: tool/make_icons.sh (web/public/brand/icon.svg). Elle düzenleme. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="{view * 1.5:g}"
    android:viewportHeight="{view * 1.5:g}">
    <group android:translateX="{pad:g}" android:translateY="{pad:g}">
        <path android:fillColor="{fg}" android:pathData="{d}" />
    </group>
</vector>
'''
    os.makedirs(os.path.join(res, 'drawable'), exist_ok=True)
    open(os.path.join(res, 'drawable/ic_launcher_foreground.xml'), 'w').write(fg_xml)
    bg_xml = f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Üretildi: tool/make_icons.sh (web/public/brand/icon.svg). Elle düzenleme. -->
<resources>
    <color name="ic_launcher_background">{bg}</color>
</resources>
'''
    open(os.path.join(res, 'values/ic_launcher_background.xml'), 'w').write(bg_xml)


def main():
    svg, out = sys.argv[1], sys.argv[2]
    view, bg, d, fg = parse(svg)
    pts = polygon(d)
    os.makedirs(out, exist_ok=True)
    draw(1024, bg, pts, fg, view).convert('RGB').save(os.path.join(out, 'icon-1024.png'))
    draw(1024, bg, pts, fg, view, inset=100, radius=0.225).save(os.path.join(out, 'icon-1024-mac.png'))
    android_xml(view, bg, d, fg)


if __name__ == '__main__':
    main()
