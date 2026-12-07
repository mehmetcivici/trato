#!/usr/bin/env bash
# Uygulamayı yerel Supabase'e (supabase start, portlar 593xx) ve yerel web'e
# (çeviri ucu, 3100) bağlı çalıştırır. Kullanım: tool/run_local.sh [-d macos] [ek flutter run argümanları]
#
# Android emülatörü: makinenin 127.0.0.1'i emülatörde 10.0.2.2'dir →
#   HOST=10.0.2.2 tool/run_local.sh -d emulator-5554
set -euo pipefail
cd "$(dirname "$0")/.."
HOST="${HOST:-127.0.0.1}"
SUPABASE_URL="${SUPABASE_URL:-http://$HOST:59321}"
# Yerel Supabase CLI'nin demo publishable anahtarı (gizli değil; `supabase status -o env`).
SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH}"
WEB_BASE_URL="${WEB_BASE_URL:-http://$HOST:3100}"

exec flutter run \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=WEB_BASE_URL="$WEB_BASE_URL" \
  "$@"
