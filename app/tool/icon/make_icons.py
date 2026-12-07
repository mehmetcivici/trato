#!/usr/bin/env python3
"""Ana simge görüntülerinden platform simgelerini üretir.

Kullanım: python3 tool/icon/make_icons.py <icon-1024.png> <icon-1024-mac.png>
Gereksinim: Pillow (PIL).

- Android: android/app/src/main/res/mipmap-*/ic_launcher.png (48–192 px) + mipmap-anydpi-v26 uyarlanır
- iOS:     ios/Runner/Assets.xcassets/AppIcon.appiconset/* (Contents.json'daki
           her boyut; App Store kuralı gereği alfa kanalı yok)
- macOS:   macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_*.png
           (kenar boşluklu, yuvarlatılmış kare)
- Windows: windows/runner/resources/app_icon.ico (16–256 px, PNG gömülü)
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def resized(src: Image.Image, px: int) -> Image.Image:
    return src.resize((px, px), Image.LANCZOS)


def android(src: Image.Image) -> None:
    sizes = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
    for density, px in sizes.items():
        out = os.path.join(ROOT, 'android/app/src/main/res', f'mipmap-{density}', 'ic_launcher.png')
        resized(src, px).save(out)
    # Android 8+ uyarlanır simge (ön plan vektörü + zemin rengi render_mark.py'den);
    # Android 13+ temalı simge için aynı vektör tek renk katman olarak.
    adaptive = os.path.join(ROOT, 'android/app/src/main/res/mipmap-anydpi-v26')
    os.makedirs(adaptive, exist_ok=True)
    open(os.path.join(adaptive, 'ic_launcher.xml'), 'w').write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- Üretildi: tool/make_icons.sh. Elle düzenleme. -->\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background" />\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@drawable/ic_launcher_foreground" />\n'
        '</adaptive-icon>\n'
    )


def appiconset(src: Image.Image, folder: str, opaque: bool) -> None:
    contents = json.load(open(os.path.join(folder, 'Contents.json')))
    for img in contents['images']:
        name = img.get('filename')
        if not name:
            continue
        base = float(img['size'].split('x')[0])
        scale = int(img.get('scale', '1x').rstrip('x'))
        px = int(round(base * scale))
        out = resized(src, px)
        if opaque:
            out = out.convert('RGB')
        out.save(os.path.join(folder, name))


def windows(src: Image.Image) -> None:
    out = os.path.join(ROOT, 'windows/runner/resources/app_icon.ico')
    src.save(out, format='ICO', sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])


def main() -> None:
    full = Image.open(sys.argv[1]).convert('RGBA')
    mac = Image.open(sys.argv[2]).convert('RGBA')
    android(full)
    appiconset(full, os.path.join(ROOT, 'ios/Runner/Assets.xcassets/AppIcon.appiconset'), opaque=True)
    appiconset(mac, os.path.join(ROOT, 'macos/Runner/Assets.xcassets/AppIcon.appiconset'), opaque=False)
    windows(full)
    print('simgeler üretildi')


if __name__ == '__main__':
    main()
