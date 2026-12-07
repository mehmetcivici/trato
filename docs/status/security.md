# Güvenlik incelemesi (salt-okunur) — Trato

Kapsam: web/src (service role kullanımı, /api uçları, sunucu eylemleri, XSS), supabase/migrations + çalışan yerel veritabanı (psql ile okuma), app/lib (Flutter). Hiçbir kod değiştirilmedi, veritabanına yazılmadı. Canlı denemeler: anonim anahtarla GET/RPC, kimliksiz POST.

Özet: Kritik bulgu yok. service role yalnız iki sunucu ucunda kullanılıyor ve ikisinde de çağıran önce doğrulanıyor. RLS tüm tablolarda açık, tüm `security definer` fonksiyonlar `search_path=''` ve içeride kimlik/rol denetimi yapıyor. Gerçek açıklar iş mantığı ve maliyet kötüye kullanımı tarafında.

## Kritik

Yok.

## Yüksek

### Y1. /api/translate: sınırsız uzunlukta RFQ metniyle Claude maliyeti şişirme
- Dosya: web/src/app/api/translate/route.ts:100-103, web/src/lib/translate.ts:40,51; supabase/migrations/20261205000004_rls.sql:144 (rfqs.details güncellenebilir), schema.sql:190 (`details text`, uzunluk kısıtı yok; yalnız `title` ≤160).
- Senaryo: Serbest kayıt olan herhangi bir alıcı, PostgREST ile doğrudan `rfqs` insert/update yaparak `details` alanına yüzlerce KB metin yazar (web formundaki sunucu eylemi de `details`'i kırpmıyor: web/src/actions/rfqs.ts:28). Sonra kendi talebi için `POST /api/translate {rfq_id}` çağırır. Uç, `details`'i iki hedef dile ayrı ayrı modele yollar. Çıktı 4096 jeton sınırını aşınca `TranslationError("truncated")` fırlar, önbelleğe yazılmaz ve aynı istek tekrar tekrar faturalanır. Sınır yalnız kullanıcı başına 30 istek/dk ve süreç belleğinde (route.ts:19); e-posta onayı kapalı olduğundan (bkz. D2) hesap sayısı sınırsız, çok örnekli dağıtımda sayaç örnek başına ayrı.
- Kanıt: `rfqs.details | text` (information_schema), kısıt listesinde yalnız title/lang/qty. route.ts:102 `translateText(anthropic, { text: rfq.details, ... })` girdi uzunluğu denetimi yok.
- Düzeltme: `rfqs.details` için `check (char_length(details) <= 4000)` (diğer serbest metin alanlarına da benzer sınır) ve uçta `text.length` üst sınırı; başarısız (truncated) denemeleri de sayan, veritabanı tabanlı ya da paylaşımlı hız sınırı.

## Orta

### O1. Sahte sipariş zinciriyle sahte değerlendirme/puan üretilebilir
- Dosya: supabase/migrations/20261205000007_rpc_trade.sql (respond_quote:120, advance_order:210), submit_review; companies.rating tetikleyicisi (reviews_rating).
- Senaryo: Saldırgan iki hesap açar (biri alıcı, biri tedarikçi; her ikisi serbest kayıt). Alıcı sohbet başlatır, tedarikçi teklif gönderir, alıcı kabul eder, tedarikçi `proforma_sent → ... → shipped`, alıcı `delivered` yapar; hiçbir ödeme/doğrulama gerekmiyor (advance_order geçişleri yalnız durum makinesine bakar; payment_confirmed için gerçek tutar eşiği yok). Ardından `submit_review` ile 5 yıldız. Tedarikçi puanı ve "yalnız teslim edilmiş siparişten gelen değerlendirme" güven iddiası boşa çıkar.
- Kanıt: respond_quote/advance_order gövdelerinde şirket doğrulaması, tutar eşiği ya da hesap yaşı denetimi yok; `submit_review` yalnız `status='delivered'` ve alıcı olmayı arıyor.
- Düzeltme: değerlendirmeyi onaylanmış ödeme (`paid_usd > 0`, tedarikçi onaylı) ve doğrulanmış/ yeterince eski hesaplarla sınırla; aynı kullanıcı/IP ilişkili hesap çiftlerini işaretle.

### O2. Doğrulanmış rozet, kimlik alanları değişince düşmüyor
- Dosya: supabase/migrations/20261205000004_rls.sql:60 (companies `name`, `website`, ... UPDATE), :74 (company_private `legal_name, tax_id, address` UPDATE); companies/company_private üzerinde tetikleyici yok.
- Senaryo: Tedarikçi doğrulanır (`verification='verified'`), sonra PostgREST ile `companies.name` ve `company_private.legal_name/tax_id` değerlerini başka bir firmanınkine çevirir; rozet ve `verified_at` korunur. Alıcılar başka bir şirket adı altında "Doğrulanmış" rozeti görür.
- Kanıt: `select tgname from pg_trigger` çıktısında companies/company_private için tetikleyici yok; kolon yetkileri authenticated'a bu alanlar için UPDATE veriyor.
- Düzeltme: doğrulanmış şirkette `name/legal_name/tax_id/address` değişince `verification`'ı `none/pending` yapan BEFORE UPDATE tetikleyicisi (ya da bu alanları yalnız RPC'ye taşı).

### O3. "Tedarikçi" rolü açık kayıtla alınıp alıcı kişisel verisi toplanabiliyor
- Dosya: supabase/migrations/20261205000013_rate_limits_cron_context.sql:111 (start_conversation_from_rfq), 20261205000004_rls.sql:51 (profiles_select → is_counterpart_profile).
- Senaryo: Herkes `role=supplier` ile kayıt olur (rol doğrulanmıyor, e-posta onayı kapalı), açık bir talebe `start_conversation_from_rfq` çağırır; sohbet açılınca `profiles_select` (is_counterpart_profile) alıcının tam adı, telefonu ve WhatsApp numarasını döndürür. Hesap başına 20 sohbet/saat; yeni hesap açmak ücretsiz olduğundan toplu toplama mümkün.
- Kanıt: start_conversation_from_rfq yalnız `require_company('supplier')` ve rate_limit çağırıyor; profiles_select politikası karşı taraf için tüm satırı veriyor (phone, whatsapp dahil).
- Düzeltme: iletişim bilgilerini (phone/whatsapp) sohbetten ayrı, yalnız alıcının açıkça paylaştığı alana taşı ya da talebe yanıt vermeyi doğrulanmış tedarikçiyle sınırla; hesap başı günlük üst sınır ekle.

### O4. Konteyner kontenjanı bedelsiz, süresiz rezerve edilebiliyor
- Dosya: supabase/migrations/20261205000007_rpc_trade.sql:354 (reserve_container_slot).
- Senaryo: Herhangi bir alıcı hesabı `p_order=null` ile açık bir konteynerin tüm `capacity_cbm` değerini tek çağrıyla ayırır; sipariş, ödeme ya da süre sınırı yok, `run_maintenance` slotları serbest bırakmıyor (yalnız cutoff'ta konteyneri kapatıyor). Platformun ikinci ana özelliği (ortak konteyner) diğer alıcılara tamamen kapatılabilir.
- Kanıt: fonksiyonda alıcı başına üst sınır, rate_limit ya da sipariş zorunluluğu yok; `run_maintenance` gövdesinde slot iptali yok.
- Düzeltme: slotu siparişe bağla ya da sürelendir (örn. 48 saat sonra otomatik iptal), alıcı başına konteyner payı üst sınırı koy.

## Düşük

### D1. HTTP güvenlik başlıkları yok
- Dosya: web/next.config.ts (headers tanımsız).
- Kanıt: `curl -sIL http://127.0.0.1:3100/es` yanıtında X-Frame-Options, Content-Security-Policy, X-Content-Type-Options, Referrer-Policy, HSTS yok. Oturum çerezleri SameSite=Lax olduğundan çapraz site iframe'de çerez gitmez, bu yüzden clickjacking etkisi sınırlı; ama savunma katmanı yok.
- Düzeltme: `headers()` ile `frame-ancestors 'none'`, `nosniff`, `Referrer-Policy`, üretimde HSTS.

### D2. Auth yapılandırması gevşek (yerel config; üretim ayarı doğrulanmalı)
- Dosya: supabase/config.toml:183 (`minimum_password_length = 6`), :227 (`enable_confirmations = false`).
- Senaryo: e-posta onayı kapalıyken herkes başkasının e-postasıyla hesap açabilir ve sınırsız sahte hesap üretebilir (Y1, O3, O1 bunu kolaylaştırıyor); doğrudan Auth API'siyle 6 karakterlik parola kabul edilir (web formu 8 istiyor, Auth buna bakmıyor).
- Düzeltme: üretim projesinde onayı aç, parola kuralını 8+ yap.

### D3. Dönüş adresi doğrulanmayan yönlendirme
- Dosya: web/src/actions/market.ts:21,25.
- Senaryo: `back` form alanı hiç doğrulanmadan `redirect(`${back}?error=...`)`'e giriyor (`https://kotu.site` olabilir). Sunucu eylemleri Origin denetimi yaptığından üçüncü taraf sayfa bunu tetikleyemez; yalnız kullanıcının kendi tarayıcısında oynanan istek etkilenir, bu yüzden düşük.
- Düzeltme: `back` değerini diğer eylemlerdeki gibi `/${lang}` önekiyle doğrula (auth.ts safeNext).

### D4. Flutter: çıkışta giden kuyruk ve bazı önbellekler temizlenmiyor
- Dosya: app/lib/data/outbox.dart:133 (PrefsOutboxStore, anahtar `outbox.v1`, kullanıcıya bağlı değil), app/lib/data/supabase/supabase_backend.dart:439 (yalnız `u.$uid` kapsamı siliniyor), :562 ve :594 (`containers.$uid`, `rfqs.$uid` anahtarları `u.` önekli değil).
- Senaryo: Ortak cihazda A çıkış yapınca gönderilmemiş mesaj metinleri düz SharedPreferences'ta kalır; B girişte kuyruk B'nin oturumuyla boşaltılmaya çalışılır (A'nın sohbetine ait olduğundan `not_participant` ile reddedilir, ama metin cihazda kalır). Önbellekteki talep/konteyner listeleri A'ya ait `is_mine/my_cbm` bilgisi içerir.
- Düzeltme: kuyruk anahtarını kullanıcıya bağla (`outbox.v1.$uid`) ve çıkışta sil; iki önbellek anahtarını `u.` kapsamına al.

### D5. company kovası SVG kabul ediyor
- Dosya: supabase/migrations/20261205000009_storage_realtime.sql:5.
- Senaryo: Web yalnız `image/jpeg` yüklüyor ama bucket `image/svg+xml` izinli; doğrudan Storage API ile betik içeren SVG yüklenip herkese açık adresi doğrudan açılırsa Supabase alan adında çalışır. Uygulama kökeniyle aynı site değilse oturum çalmaz; etki sınırlı. Storage'ın SVG için CSP sandbox gönderip göndermediğini doğrulamadım.
- Düzeltme: MIME listesinden `image/svg+xml`'i çıkar.

## Doğrulanmadı

- Hosted Supabase'te `additional_redirect_urls` / `site_url` üretim değerleri (config.toml yalnız yerel adresleri içeriyor; üretimde gerçek alan adına çekilmeli).
- `companies.website` alanına veritabanı seviyesinde şema kısıtı yok (web eylemi `http(s)` zorluyor ama PostgREST yoluyla `javascript:` yazılabilir). web/src/app/[lang]/proveedores/[slug]/page.tsx:165'te `href={s.website}` var; kurulu React 19.3.1 `javascript:` adreslerini engelliyor (renderToStaticMarkup ile denendi), dolayısıyla yalnız `http(s)` dışı garip şemalar/kimlik avı bağlantısı riski kaldı. Sömürü kanıtlanmadı.
- Birden fazla sunucu örneğinde /api/translate sayacının paylaşılmaması (kod okumasından; dağıtım topolojisi bilinmiyor).

## İncelendi, sorun bulunmadı

- service role: yalnız web/src/lib/supabase/admin.ts (`server-only`) ve iki uç; istemci paketine, NEXT_PUBLIC değişkenine ya da "use client" içe aktarmasına sızmıyor, app/lib içinde service role/gizli anahtar yok.
- /api/translate kimlik doğrulaması (Bearer ya da çerez, `getUser` ile doğrulama), mesaj için taraf denetimi (RLS'li istemciyle), kimliksiz istek 401 (curl ile doğrulandı).
- /api/translate istem enjeksiyonu: sistem istemi mesajı veri olarak çerçeveliyor, `<message>` etiketi kaçışlanıyor, model çıktısı yalnız `translations` jsonb alanına yazılıyor, araç/eylem yok, React metin olarak basıyor.
- /api/fx/refresh: CRON_SECRET tanımsızsa 503, karşılaştırma SHA-256 + sabit zamanlı; kimliksiz POST 401 (curl).
- Tüm public tablolarda RLS açık (sorgu: RLS'siz tablo yok); `private` şemasındaki `rate_events` yalnız postgres'e açık.
- Tüm 24 `security definer` fonksiyonda `search_path=''`; admin_*, advance_order, confirm_payment, respond_quote, reserve_container_slot, request_verification, start_conversation_from_rfq içinde `is_admin()` ya da `require_company/require_order` + sahiplik denetimi var; anonim `admin_overview` çağrısı `42501` döndü.
- EXECUTE yetkileri: yazma RPC'leri yalnız authenticated; run_maintenance/refresh_conversation_stats yalnız service_role.
- Görünümler: supplier_directory `security_invoker`; rfq_board/container_board/supplier_reviews tanımlayıcı sahipli ama alıcı kimliği/kişisel alan içermiyor; admin_verification_queue anon'a kapalı ve `is_admin()` süzgeci var.
- profiles/companies: UPDATE kolon yetkileri role, kind, verification, owner_id, verified_at alanlarını kapsamıyor; rol yükseltme yolu yok. complete_onboarding yalnız buyer/supplier kabul ediyor.
- Referans tabloları (fx_rates, duty_rates, freight_rates, ports, categories) yazma yalnız admin politikasıyla.
- Depolama: catalog/company yazma yalnız kendi şirket klasörüne; chat/docs okuma-yükleme yalnız taraflara, UPDATE/DELETE politikası yok (ezme/silme kapalı); özel belgeler özel kovada, imzalı URL ile açılıyor; yol önek ve `..` denetimi RPC'lerde (send_message, advance_order, report_payment).
- Realtime yayınındaki tablolar RLS'li; messages/orders/notifications için taraf politikaları var.
- Sunucu eylemleri: kimlik/sahiplik RPC ve RLS ile sunucuda; service role ile birleşen eylem yok; auth/supplier yönlendirmelerinde `safeNext`/`safeBack` önek denetimi var (proxy.ts de aynı).
- /admin yolu: proxy.ts rol dışı herkese 404, DB tarafında da `is_admin()`.
- Mesaj/teklif/talep hız sınırları veritabanında (mesaj 30/dk, teklif 30/saat, talep 10/gün, sohbet 20/saat).
- XSS: tek `dangerouslySetInnerHTML` JSON-LD ve `<` karakterini `<` yapıyor; kullanıcı içeriği React metni olarak basılıyor; markdown yalnız depodaki yardım içeriğinden geliyor.
- Flutter: yalnız publishable anahtar `--dart-define` ile veriliyor, gizli anahtar yok; çıkışta `u.$uid` önbellek kapsamı temizleniyor.
- PostgREST filtre enjeksiyonu: web/src içinde `.or()/.ilike()` ile ham kullanıcı girdisi birleştirilmiyor.

## Düzeltmeler (6 Ara 2026)

- **Y1**: `20261206000001_security_hardening.sql` — CHECK sınırları: rfqs.details ve messages.body ≤ 4000 karakter; companies.about ≤ 6500, products.title ≤ 600, description ≤ 12500, specs ≤ 20000 (jsonb `length(col::text)`); company_private alanları (unvan 200, vergi no 40, adres 400, notlar 2000). `/api/translate`: metin > 4000 karakter ise 413 `text_too_long` (model çağrılmaz); `truncated/refused/empty` sonucu 10 dk bellekte hatırlanır, aynı içerik için model çağrılmadan 422 `recently_failed` döner (web/src/lib/translate.ts `failureMemo`). Paylaşımlı/veritabanı tabanlı hız sınırı yapılmadı (çok örnekli dağıtımda sayaç ve olumsuz önbellek örnek başına).
- **O2**: aynı migration — `companies.name` (sahip değiştirirse) ve `company_private.legal_name/tax_id` değişince doğrulanmış şirket `pending`'e döner, `verified_at` temizlenir, `verification_requested_at` = now(). Admin (`is_admin()`), oturumsuz (servis) yazımlar ve doğrulama RPC'leri etkilenmez.
- **D5**: `company` kovasının izinli MIME listesinden `image/svg+xml` çıkarıldı; web yükleme denetimleri zaten yalnız jpeg/png/webp, Flutter (app/lib) tarafında SVG izni bulunamadı.
- **D1**: web/next.config.ts `headers()` — nosniff, X-Frame-Options DENY, Referrer-Policy strict-origin-when-cross-origin, Permissions-Policy (kamera/mikrofon/konum kapalı), yalnız üretimde HSTS. Tam CSP sonraki tur.
- **D3**: `safeLocalPath` (web/src/lib/safe-path.ts) ile market.ts `back` doğrulanıyor (`/` ile başlar, `//` ve `/\` değil, ters eğik çizgi/denetim karakteri yok); birim testi eklendi. Diğer eylemlerde (auth.ts, supplier.ts) zaten önek denetimi var.
