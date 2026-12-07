# Web — bildirimler, hesap, admin (5 Ara 2026)

Kapsam (yönetici daraltması): favoriler, şifre değiştirme, admin referans tabloları ÇIKARILDI (kod silindi).
- Bildirimler: üst çubukta zil (okunmamış sayısı, son 10 paneli, Esc/odak, dışarı tıkla kapanır), `/[lang]/notificaciones` (20'şerli sayfa), tıkla = okundu (iyimser), "tümünü okundu yap", Realtime (`notifications` → `router.refresh()`; zil + mobil hesap rozeti + sayfa). Metin/hedef: `components/notifications/describe.ts` (Dalga 4 yükleri + eski satırlar için yedek anahtarlar; `verification_result` dahil).
- Hesap `/cuenta`: profil (ad, telefon, WhatsApp — E.164 normalleştirme, dil → çerez + yönlendirme), veri tasarrufu (çerez + `profiles.data_saver`), alıcı şirket vitrini + `company_private` ("herkese açık değildir"), `request_verification`, çıkış; tedarikçiye `/proveedor/empresa` bağlantısı.
- Admin `/[lang]/admin`: `admin_overview` sayıları, `admin_verification_queue` (bekleyen/tümü), onayla/reddet/beklemeye al + not (`admin_set_verification`). Admin dışına (oturumsuz dahil) 404: `proxy.ts` rewrite.
## Doğrulama
`typecheck` (kendi dosyalarımda temiz), `lint` (kendi dosyalarımda uyarı yok). `node scripts/e2e-account.mjs` (BASE localhost:3100) → 16/16 PASS: teklif→zil canlı (~0,8–1,9 sn), panel metni, Esc+odak, tıkla→sohbet+okundu, bildirim sayfası bağlantıları (sohbet/sipariş/konteyner), tümünü okundu, geçersiz telefon, profil/RIF kaydı, dil tr→es, veri tasarrufu (DB + -thumb), admin onay→vitrin "Verificado"→geri al, /admin 404/404/200. Demo hesapları geri bırakılır.
Ekran görüntüleri: `docs/shots/web-account-{panel,notificaciones,cuenta,admin}-{390,1440}.png`.
## Ortak dosya eklemeleri
`app-shell.tsx` (zil, admin gezinme, hesap rozeti), `nav.tsx` (admin anahtarı), `proxy.ts` (notificaciones korumalı, /admin 404), `data/source.ts` (`extends AccountMethods`), `data/supabase/source.ts` + `fixtures/source.ts` (spread), `dict/*/index.ts` + `errors.ts`, `data-saver-toggle.tsx` (`persist`), `lib/database.types.ts` (`npm run types`).
## Notlar / doğrulanmayanlar
- Tarayıcı testi `http://localhost:3100` ile çalışır; `127.0.0.1` kökeninden Next dev HMR'ı reddeder ve sayfa hidrate olmaz.
- `LiveSync` yerine zil bileşeni kendi Realtime kanalını açar (LiveSync'e dokunulmadı).
- `/pedidos/[id]` sayfası başka ajanın işi; bağlantılar ona gider. `request_verification` arayüzü yalnız kodla/SSR'la denendi (e2e'de tıklanmadı). Mobil bildirim sayfası/hesap görüntüleri alındı ama alt çubuk tam sayfa çekimde ortada görünür (yalnız çekim artığı).
- Arka uç eksiği: yok (Dalga 4 yükleri yeterli); eski satırlarda `quote_accepted` yükünde karşı şirket adı yok.
