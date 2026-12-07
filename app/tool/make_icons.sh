#!/usr/bin/env bash
# Uygulama simgelerini web marka işaretinden üretir (Android, iOS, macOS, Windows).
# Kaynak: ../web/public/brand/icon.svg (web PWA simgeleriyle aynı işaret; web/scripts/icons.mjs).
# 1) tool/icon/render_mark.py: SVG'yi Pillow ile 1024 px ana görüntülere çizer (+ Android vektörü).
# 2) tool/icon/make_icons.py: her platformun boyutlarına küçültür.
# Gereksinim: python3 + Pillow. Yeni pub bağımlılığı yok.
set -euo pipefail
cd "$(dirname "$0")/.."

SVG=../web/public/brand/icon.svg
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
python3 tool/icon/render_mark.py "$SVG" "$OUT"
python3 tool/icon/make_icons.py "$OUT/icon-1024.png" "$OUT/icon-1024-mac.png"
