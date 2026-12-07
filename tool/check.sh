#!/usr/bin/env bash
# Trato · arka uç tek kapı:
#   0) tool/gen-reference-seed.mjs (docs/research JSON → supabase/seed_rates.sql)
#   1) supabase db reset        (migration'lar + seed.sql + seed_rates.sql)
#   2) supabase test db         (pgTAP: RLS, RPC kuralları, indirilmiş maliyet, eşzamanlılık)
#   3) seed/load.mjs --sample   (örnek katalog; iki kez → idempotentlik)
#   4) seed/catalog.json varsa: yeniden reset + gerçek katalog (DB gerçek içerikle kalır)
#   5) tipler: supabase/types/database.types.ts yeniden üretilir ve değişiklik varsa bildirilir
# Seçenekler: --no-real (4. adımı atla), --no-types (5. adımı atla)
set -euo pipefail
export PATH="$HOME/flutter/bin:$HOME/.orbstack/bin:$HOME/.local/bin:/opt/homebrew/bin:$PATH"
cd "$(dirname "$0")/.."

REAL=1; TYPES=1
for a in "$@"; do
  case "$a" in
    --no-real) REAL=0 ;;
    --no-types) TYPES=0 ;;
  esac
done

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

step() { printf '\n▶ %s\n' "$*"; }
quiet() { grep -v -e 'new version of Supabase CLI' -e 'recommend updating' || true; }

if ! supabase status >/dev/null 2>&1; then
  step "supabase start"
  supabase start 2>&1 | quiet | tail -5
fi

step "referans oran tohumu (docs/research → supabase/seed_rates.sql)"
node tool/gen-reference-seed.mjs

step "supabase db reset"
supabase db reset 2>&1 | quiet | grep -E 'Applying|Seeding|Finished|ERROR|error' || true
supabase status >/dev/null 2>&1 || { echo "✗ supabase çalışmıyor"; exit 1; }

step "supabase test db"
supabase test db 2>&1 | quiet | grep -v NOTICE | tee "$TMP/test.log" | tail -12
grep -q '^Result: PASS' "$TMP/test.log" || { echo "✗ pgTAP başarısız"; exit 1; }

if [ ! -d seed/node_modules/@supabase/supabase-js ]; then
  step "seed bağımlılıkları"
  (cd seed && npm install --no-audit --no-fund --silent)
fi

step "yükleyici: örnek katalog (1. çalıştırma)"
node seed/load.mjs --sample
step "yükleyici: örnek katalog (2. çalıştırma, idempotent olmalı)"
node seed/load.mjs --sample | tail -3

if [ "$REAL" = 1 ] && [ -f seed/catalog.json ]; then
  step "gerçek katalog: reset + seed/catalog.json"
  supabase db reset 2>&1 | quiet | grep -E 'Finished|ERROR|error' || true
  node seed/load.mjs
fi

if [ "$TYPES" = 1 ]; then
  step "tipler"
  supabase gen types typescript --local 2>/dev/null > "$TMP/types.ts"
  if ! cmp -s "$TMP/types.ts" supabase/types/database.types.ts; then
    cp "$TMP/types.ts" supabase/types/database.types.ts
    echo "supabase/types/database.types.ts güncellendi"
  else
    echo "tipler güncel"
  fi
fi

printf '\n✓ tool/check.sh yeşil\n'
