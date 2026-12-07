#!/usr/bin/env bash
# Altın ekran görüntülerini yeniden üretir ve docs/shots/ altına kopyalar.
# Çıktı: docs/shots/app-<ekran>-<boyut>[-dark|-tr|-en].png
set -euo pipefail
cd "$(dirname "$0")/.."

flutter test --update-goldens --tags golden
mkdir -p ../docs/shots
cp test/golden/goldens/app-*.png ../docs/shots/
ls ../docs/shots/app-*.png | wc -l | xargs echo "kopyalanan görüntü:"
