#!/usr/bin/env bash
# Trato · gerçek paralel oturumlarla yarış durumu sınaması.
#
#   supabase/tests/concurrency/run.sh            # çıkış 0 = tüm yarışlar güvenli
#   DB=postgresql://… supabase/tests/concurrency/run.sh
#
# Her senaryo ayrı psql bağlantılarıyla (ayrı arka uç süreçleri) çalışır. Kimlik taklidi:
#   begin; set local role authenticated; set local "request.jwt.claims" = '{"sub":…}'; <rpc>; commit;
# Eşzamanlı başlatma: denetçi oturum pg_advisory_lock(777001, n) tutar; işçiler önce
# pg_advisory_xact_lock_shared(777001, n) bekler; kilit bırakılınca hepsi aynı anda koşar.
# Sıralı araya girme (kayıp güncelleme / kilitlenme): 1. oturum RPC'yi yapıp işlemi açık tutar
# (kapıda bekler), 2. oturumun kilitte beklediği pg_stat_activity'den görülünce kapı açılır.
#
# Test verisi: kullanıcılar '@conc.test'; başta ve sonda silinir
# (cleanup.psql). Demo hesaplarına / tohum verisine dokunulmaz.
set -u
export PATH="$HOME/.orbstack/bin:$HOME/.local/bin:/opt/homebrew/bin:$PATH"
DB="${DB:-postgresql://postgres:postgres@127.0.0.1:59322/postgres}"
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(mktemp -d "${TMPDIR:-/tmp}/trato-conc.XXXXXX")"
WORKER_OPTS="-c statement_timeout=60000 -c lock_timeout=30000"
FAILS=0
PASSES=0

q() { psql -X -At -v ON_ERROR_STOP=1 "$DB" -c "$1" 2>&1; }
uid() { echo "c0ffee00-0000-4000-8000-0000000000$1"; }
co()  { q "select id from public.companies where owner_id = '$(uid "$1")'"; }

ok()   { PASSES=$((PASSES + 1)); echo "  OK    $1"; }
fail() { FAILS=$((FAILS + 1));   echo "  FAIL  $1"; }
check() { # ad, sql (t/f döner), ayrıntı sql
  local r; r="$(q "$2")"
  local d=""; [ -n "${3:-}" ] && d=" [$(q "$3" | tr '\n' ' ')]"
  if [ "$r" = "t" ]; then ok "$1$d"; else fail "$1$d"; fi
}

cleanup() {
  for app in $(q "select application_name from pg_stat_activity where application_name like 'conc_%'"); do
    q "select pg_terminate_backend(pid) from pg_stat_activity where application_name = '$app'" >/dev/null
  done
  psql -X -q -v ON_ERROR_STOP=1 "$DB" -f "$HERE/cleanup.psql" >/dev/null 2>&1 || echo "uyarı: temizlik hatası"
}

# Kimlikli işçi: app adı, kullanıcı etiketi, SQL gövdesi. Çıktı $OUT/app.log, çıkış kodu $OUT/app.rc
run_as() {
  local app="$1" who="$2" body="$3"
  local sql="begin; set local role authenticated; set local \"request.jwt.claims\" = '{\"sub\":\"$(uid "$who")\",\"role\":\"authenticated\"}'; $body; commit;"
  PGAPPNAME="$app" PGOPTIONS="$WORKER_OPTS" psql -X -At -v ON_ERROR_STOP=1 "$DB" -c "$sql" >"$OUT/$app.log" 2>&1
  echo $? >"$OUT/$app.rc"
}

wait_for() { # sql 't' olana kadar (en çok 20 sn)
  local i
  for i in $(seq 1 200); do
    [ "$(q "$1")" = "t" ] && return 0
    sleep 0.1
  done
  echo "  (zaman aşımı: $1)"; return 1
}

gate_hold() { # n — kapıyı kapat (oturum kilidi)
  PGAPPNAME="conc_gate_$1" PGOPTIONS="-c statement_timeout=0" \
    psql -X -q "$DB" -c "select pg_advisory_lock(777001, $1)" -c "select pg_sleep(300)" >/dev/null 2>&1 &
  wait_for "select exists (select 1 from pg_locks where locktype = 'advisory' and classid = 777001 and objid = $1 and objsubid = 2 and granted)"
}
gate_release() { q "select pg_terminate_backend(pid) from pg_stat_activity where application_name = 'conc_gate_$1'" >/dev/null; }
waiting_on_lock() { # app — kilit bekliyor mu
  wait_for "select exists (select 1 from pg_stat_activity where application_name = '$1' and wait_event_type = 'Lock')"
}
succ() { # önek → başarılı işçi sayısı
  local n=0 f
  for f in "$OUT/$1".*.rc; do [ "$(cat "$f")" = "0" ] && n=$((n + 1)); done
  echo $n
}
errs() { cat "$OUT/$1".*.log 2>/dev/null | grep -o 'ERROR: *[a-z_0-9 ]*' | sed 's/ERROR: *//' | sort | uniq -c | tr -s ' ' | tr '\n' ';'; }

# Paralel: önek, gövde (gövdede {i} → sıra no), kullanıcı etiketleri (her biri bir oturum)
parallel_users() {
  local pfx="$1" body="$2"; shift 2
  local n=$# i=0 who
  gate_hold 1 >/dev/null
  for who in "$@"; do
    i=$((i + 1))
    run_as "conc_${pfx}.$i" "$who" "select pg_advisory_xact_lock_shared(777001, 1); ${body//\{i\}/$i}" &
  done
  wait_for "select count(*) >= $n from pg_stat_activity where application_name like 'conc_${pfx}.%' and wait_event = 'advisory'" >/dev/null
  gate_release 1
  wait
  for i in $(seq 1 "$n"); do mv "$OUT/conc_${pfx}.$i.rc" "$OUT/$pfx.$i.rc"; mv "$OUT/conc_${pfx}.$i.log" "$OUT/$pfx.$i.log"; done
}
# Paralel, tek kullanıcı: önek, kişi sayısı, kullanıcı, gövde
parallel() {
  local pfx="$1" n="$2" who="$3" body="$4" users=() i
  for i in $(seq 1 "$n"); do users+=("$who"); done
  parallel_users "$pfx" "$body" "${users[@]}"
}

# Araya girme: 1. oturum gövdesini yapar ve kapı 2'de işlem açık bekler; 2. oturum başlar,
# kilitte beklediği görülünce kapı açılır.
interleave() { # önek, kullanıcı1, gövde1, kullanıcı2, gövde2
  local pfx="$1"
  gate_hold 2
  run_as "conc_${pfx}_1" "$2" "$3; select pg_advisory_xact_lock_shared(777001, 2)" &
  wait_for "select exists (select 1 from pg_stat_activity where application_name = 'conc_${pfx}_1' and wait_event = 'advisory')" >/dev/null
  run_as "conc_${pfx}_2" "$4" "$5" &
  waiting_on_lock "conc_${pfx}_2" >/dev/null || true
  gate_release 2
  wait
}

trap cleanup EXIT
echo "== hazırlık (artık temizliği + fikstür)"
cleanup
if ! psql -X -q -v ON_ERROR_STOP=1 "$DB" -f "$HERE/setup.psql" >"$OUT/setup.log" 2>&1; then
  cat "$OUT/setup.log"; echo "fikstür kurulamadı"; exit 2
fi

CO_B1=$(co b1); CO_B4=$(co b4); CO_A1=$(co a1); CO_A2=$(co a2)
CONV_B1=$(q "select id from public.conversations where buyer_company_id = '$CO_B1' and supplier_company_id = '$CO_A1'")
Q1=$(q "select id from public.quotes where conversation_id = '$CONV_B1' and notes = 'q1'")
Q2=$(q "select id from public.quotes where conversation_id = '$CONV_B1' and notes = 'q2'")

echo "== 1. respond_quote: aynı teklif 6 kez paralel kabul"
parallel acc 6 b1 "select public.respond_quote('$Q1', true)"
check "tek kabul ($(succ acc) başarılı; $(errs acc))" \
  "select $(succ acc) = 1 and (select count(*) from public.orders where quote_id = '$Q1') = 1"
O1=$(q "select id from public.orders where quote_id = '$Q1'")

echo "== 2. respond_quote(kabul) ↔ withdraw_quote yarışı"
# oturum 1 = alıcı kabul eder, oturum 2 = tedarikçi geri çeker (CASE yalnız seçilen dalı çalıştırır)
parallel_users aw "select case when auth.uid() = '$(uid b1)' then public.respond_quote('$Q2', true)::text
                               else public.withdraw_quote('$Q2')::text end" b1 a1
check "tek kazanan, durum tutarlı ($(q "select status from public.quotes where id = '$Q2'"))" \
  "select (status = 'accepted' and (select count(*) from public.orders where quote_id = '$Q2') = 1)
       or (status = 'withdrawn' and (select count(*) from public.orders where quote_id = '$Q2') = 0)
     from public.quotes where id = '$Q2'"
check "yalnız bir çağrı başarılı ($(succ aw) başarılı; $(errs aw))" "select $(succ aw) = 1"

echo "== 3. advance_order: aynı geçiş (confirmed→proforma_sent) 6 kez paralel"
parallel adv 6 a1 "select public.advance_order('$O1', 'proforma_sent')"
check "tek geçiş ($(succ adv) başarılı; $(errs adv))" \
  "select $(succ adv) = 1 and (select count(*) from public.order_events where order_id = '$O1' and status = 'proforma_sent') = 1"

echo "== 4. report_payment: 4 paralel bildirim"
parallel rep 4 b1 "select public.report_payment('$O1', 'zelle', 25, 'r{i}', null)"
check "durum bir kez payment_reported ($(succ rep) ödeme kaydı)" \
  "select (select status from public.orders where id = '$O1') = 'payment_reported'
      and (select count(*) from public.order_events where order_id = '$O1' and status = 'payment_reported') = 1
      and (select count(*) from public.payments where order_id = '$O1') = $(succ rep)"

echo "== 5. confirm_payment: aynı ödeme 6 kez paralel; sonra kalanlar paralel"
P1=$(q "select id from public.payments where order_id = '$O1' order by reported_at, id limit 1")
parallel cnf 6 a1 "select public.confirm_payment('$P1')"
check "tek onay ($(succ cnf) başarılı; $(errs cnf))" \
  "select $(succ cnf) = 1 and (select paid_usd from public.orders where id = '$O1') = 25"
i=0
for p in $(q "select id from public.payments where order_id = '$O1' and confirmed_at is null"); do
  i=$((i + 1)); run_as "conc_cnf2.$i" a1 "select public.confirm_payment('$p')" &
done
wait
check "paid_usd = onaylı ödemeler toplamı ($(q "select paid_usd from public.orders where id = '$O1'"))" \
  "select o.paid_usd = (select sum(amount_usd) from public.payments p where p.order_id = o.id and p.confirmed_at is not null)
      and o.paid_usd = (select sum(amount_usd) from public.payments p where p.order_id = o.id)
      and (select count(*) from public.order_events e where e.order_id = o.id and e.status = 'payment_confirmed') = 1
     from public.orders o where o.id = '$O1'"

echo "== 6. submit_review: 6 paralel değerlendirme"
for s in in_production ready_to_ship shipped; do run_as conc_seq a1 "select public.advance_order('$O1', '$s')"; done
run_as conc_seq b1 "select public.advance_order('$O1', 'delivered')"
parallel rev 6 b1 "select public.submit_review('$O1', 5, 'ok')"
check "tek değerlendirme ($(succ rev) başarılı; $(errs rev))" \
  "select $(succ rev) = 1 and (select count(*) from public.reviews where order_id = '$O1') = 1"

echo "== 7. puan (rating_count/avg) kayıp güncelleme: iki alıcı aynı tedarikçiye aynı anda"
O_B2=$(q "select id from public.orders where buyer_company_id = '$(co b2)'")
O_B3=$(q "select id from public.orders where buyer_company_id = '$(co b3)'")
interleave rat b2 "select public.submit_review('$O_B2', 5, '')" b3 "select public.submit_review('$O_B3', 1, '')"
check "rating_count = değerlendirme sayısı" \
  "select c.rating_count = (select count(*) from public.reviews r where r.supplier_company_id = c.id)
      and c.rating_avg = (select round(avg(rating)::numeric, 2) from public.reviews r where r.supplier_company_id = c.id)
     from public.companies c where c.id = '$CO_A2'" \
  "select 'rating_count=' || rating_count || ' avg=' || rating_avg || ' gerçek=' || (select count(*) from public.reviews r where r.supplier_company_id = c.id) from public.companies c where c.id = '$CO_A2'"

echo "== 8. rfqs.quote_count kayıp güncelleme: iki tedarikçi aynı talebe aynı anda teklif"
RFQ4=$(q "select id from public.rfqs where buyer_company_id = '$CO_B4'")
CV_A1=$(q "select id from public.conversations where buyer_company_id = '$CO_B4' and supplier_company_id = '$CO_A1'")
CV_A2=$(q "select id from public.conversations where buyer_company_id = '$CO_B4' and supplier_company_id = '$CO_A2'")
ITEMS='[{"description":"rfq","qty":1,"unit_price_usd":1}]'
interleave rfq a1 "select public.send_quote('$CV_A1', '{\"rfq_id\":\"$RFQ4\"}', '$ITEMS')" \
                a2 "select public.send_quote('$CV_A2', '{\"rfq_id\":\"$RFQ4\"}', '$ITEMS')"
check "quote_count = gerçek teklif sayısı" \
  "select r.quote_count = (select count(*) from public.quotes q where q.rfq_id = r.id and q.status <> 'withdrawn') from public.rfqs r where r.id = '$RFQ4'" \
  "select 'quote_count=' || quote_count || ' gerçek=' || (select count(*) from public.quotes q where q.rfq_id = r.id) from public.rfqs r where r.id = '$RFQ4'"

echo "== 9. advance_order(cancelled): alıcı ↔ tedarikçi aynı siparişi aynı anda iptal eder"
O_B7=$(q "select id from public.orders where buyer_company_id = '$(co b7)'")
parallel_users cxl "select public.advance_order('$O_B7', 'cancelled')" b7 a1
check "tek iptal ($(succ cxl) başarılı; $(errs cxl))" \
  "select $(succ cxl) = 1 and (select status from public.orders where id = '$O_B7') = 'cancelled'
      and (select count(*) from public.order_events where order_id = '$O_B7' and status = 'cancelled') = 1"

echo "== 10a. aynı konuşmaya eşzamanlı mesajlar: alıcı ×4 + tedarikçi ×4"
parallel_users msg "select (public.send_message('$CONV_B1', 'msg {i}', null, gen_random_uuid())).id" b1 a1 b1 a1 b1 a1 b1 a1
check "hepsi gönderildi, kilitlenme yok ($(succ msg) başarılı; $(errs msg))" \
  "select $(succ msg) = 8 and (select count(*) from public.messages where conversation_id = '$CONV_B1' and body like 'msg %') = 8"

echo "== 10b. hız sınırı (rfqs insert, 10/gün): 9 olay dolu, 10 paralel talep"
CO_B2=$(co b2)
q "insert into private.rate_events (user_id, action) select '$(uid b2)', 'rfq_insert' from generate_series(1, 9)" >/dev/null
parallel rlr 10 b2 "insert into public.rfqs (buyer_company_id, title, qty, dest_port) values ('$CO_B2', 'conc rl {i}', 1, 'VELAG')"
check "sınır aşılmadı ($(succ rlr) başarılı; $(errs rlr))" \
  "select $(succ rlr) = 1 and (select count(*) from public.rfqs where buyer_company_id = '$CO_B2' and title like 'conc rl %') = 1" \
  "select 'olay=' || count(*) from private.rate_events where user_id = '$(uid b2)' and action = 'rfq_insert'"

echo "== 10c. hız sınırı (send_message, 30/dk): pencere 29'a doldurulur, 10 paralel mesaj"
q "insert into private.rate_events (user_id, action) select '$(uid b1)', 'send_message' from generate_series(1, 29 - (select count(*)::int from private.rate_events where user_id = '$(uid b1)' and action = 'send_message' and created_at > now() - interval '1 minute'))" >/dev/null
parallel rl 10 b1 "select (public.send_message('$CONV_B1', 'rl {i}', 'es', gen_random_uuid())).id"
check "sınır aşılmadı ($(succ rl) başarılı; $(errs rl))" \
  "select $(succ rl) = 1 and (select count(*) from private.rate_events where user_id = '$(uid b1)' and action = 'send_message' and created_at > now() - interval '1 minute') <= 30"

echo "== 11. çift sohbet: start_conversation ×6 ve start_conversation_from_rfq ×6"
parallel sc 6 b3 "select public.start_conversation('$CO_A1')"
check "start_conversation tek sohbet, hepsi aynı id ($(succ sc) başarılı)" \
  "select $(succ sc) = 6 and (select count(*) from public.conversations where buyer_company_id = '$(co b3)' and supplier_company_id = '$CO_A1') = 1
      and $(cat "$OUT"/sc.*.log | grep -E '^[0-9a-f-]{36}$' | sort -u | wc -l) = 1"
RFQ6=$(q "select id from public.rfqs where buyer_company_id = '$(co b6)'")
parallel sr 6 a1 "select public.start_conversation_from_rfq('$RFQ6')"
check "start_conversation_from_rfq tek sohbet, hepsi aynı id ($(succ sr) başarılı)" \
  "select $(succ sr) = 6 and (select count(*) from public.conversations where buyer_company_id = '$(co b6)' and supplier_company_id = '$CO_A1') = 1
      and $(cat "$OUT"/sr.*.log | grep -E '^[0-9a-f-]{36}$' | sort -u | wc -l) = 1"

echo "== 12. complete_onboarding: aynı kullanıcı 6 kez paralel (çift tıklama)"
parallel onb 6 e1 "select public.complete_onboarding('buyer', 'E1', 'Conc E1 Ltd', null, null, null, 'es')"
check "hepsi başarılı, tek şirket ($(succ onb) başarılı; $(errs onb))" \
  "select $(succ onb) = 6 and (select count(*) from public.companies where owner_id = '$(uid e1)') = 1"

echo "== 13. complete_onboarding: 6 kullanıcı aynı şirket adıyla aynı anda (slug yarışı)"
parallel_users slug "select public.complete_onboarding('buyer', 'X', 'Conc Ayni Isim', null, null, null, 'es')" e2 e3 e4 e5 e6 e7
check "hepsi kayıt oldu, slug'lar benzersiz ($(succ slug) başarılı; $(errs slug))" \
  "select $(succ slug) = 6 and (select count(distinct slug) from public.companies c join auth.users u on u.id = c.owner_id where u.email like 'ue%@conc.test' and c.name = 'Conc Ayni Isim') = 6"

echo
echo "SONUÇ: $PASSES geçti, $FAILS kaldı  (günlükler: $OUT)"
[ "$FAILS" -eq 0 ]
