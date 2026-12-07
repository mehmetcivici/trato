# web/ — çalışma kuralları

Bu klasörde aynı anda birden fazla ajan çalışır. Önce `../docs/BRIEF.md` §3 (tasarım dili; "Yapılmayacaklar"
bağlayıcı), sonra bu dosya. Arka uç sözleşmesi: `../docs/status/backend.md` (RPC alanları, hata kodları).

## Klasör yapısı

```
src/
  app/[lang]/<rota>/page.tsx   sayfalar (dil kök parametre; /design ayrı kök düzen)
  app/api/<uç>/route.ts         HTTP uçları (yalnız BRIEF §2.3'tekiler: /api/translate …)
  actions/<özellik>.ts          sunucu eylemleri — özellik başına bir dosya ("use server")
  actions/result.ts             Result<T> + attempt() (hata → makine kodu)
  components/ui/                ilkel ögeler (Button, form, states) — değiştirmeden önce sor
  components/trade/             imza ögeler (PriceTag, VolumeBar, QuoteCard …)
  components/<özellik>/         özelliğe ait bileşenler (chat/, auth/ …)
  data/types.ts                 satır tipleri (şema + RPC dönüşleri, snake_case)
  data/source.ts                DataSource arayüzü (her yöntemin üstünde karşılık gelen RPC)
  data/supabase/                Supabase uygulaması: source.ts, map.ts (numeric→number), errors.ts
  data/fixtures/                sabit veri uygulaması (TRATO_DATA=fixtures, /design)
  data/index.ts                 data() ve getContext() (my_context, istek başına önbellekli)
  i18n/dict/<lang>/<alan>.ts    sözlük ad alanları (common, market, messages, auth, errors, supplier …)
  i18n/errors.ts                errorText(t.errors, code) — makine kodu → kullanıcı metni (tek yer)
  lib/supabase/                 server.ts (RSC/eylem), browser.ts (Realtime), admin.ts (service role), proxy-session.ts
  proxy.ts                      dil yönlendirme + oturum yenileme + korunan sayfa / kayıt tamamlama yönlendirmesi
```

## Çakışmasız çalışma

1. **Her ajan kendi rota klasöründe** (`src/app/[lang]/<senin-rotan>/`), **kendi eylem dosyasında**
   (`src/actions/<özellik>.ts`) ve **kendi sözlük dosyasında** (`src/i18n/dict/{es,tr,en}/<alan>.ts`) çalışır.
2. Ortak dosyalara (`data/types.ts`, `data/source.ts`, `data/supabase/source.ts`, `data/fixtures/source.ts`,
   `i18n/dict/*/index.ts`, `components/shell/*`, `globals.css`) **yalnız ekleme** yapılır: yeni tip/yöntem/anahtar
   eklenir; var olanın imzası, adı, sırası değiştirilmez, silinmez. Değişiklik gerekiyorsa raporda öner.
3. **Kendi derleme klasörü ve portu**: aynı anda iki `next dev` aynı `.next`'i paylaşamaz.
   ```
   NEXT_DIST_DIR=.next-<ajan> PORT=31xx npm run dev     # ör. .next-orders 3102
   ```
   `next.config.ts` `distDir`'i `NEXT_DIST_DIR`'den okur. Supabase Auth yönlendirme izinleri 3100'e göre;
   başka portta giriş/çıkış çalışır (yönlendirme sunucu tarafında), e-posta bağlantılı akışlar çalışmaz.
4. Disk dar: işin bitince sunucunu kapat ve kendi `.next-<ajan>` klasörünü sil.
5. `git commit` yapma; yönetici yapar.

## Yeni sayfa ekleme

1. `src/app/[lang]/<rota>/page.tsx`. Dil: `const lang = await getLang()` (kök parametre; `params` beklenmez →
   sayfa kabuğu statik kalır). Sözlük: `const t = getDict(lang)`.
2. Veri okuyan her şeyi bir alt bileşene koy ve `<Suspense fallback={<Skeleton…/>}>` ile sar (aşağıdaki kural).
3. Oturum gerektiriyorsa `src/proxy.ts` içindeki `PROTECTED` düzenli ifadesine yolu **ekle**.
4. Gezinmeye girecekse `components/shell/app-shell.tsx` → `navItems()` içine **ekle** (role göre).
5. Metinler yalnız sözlükten; yeni ad alanı açıyorsan üç dilde dosyayı yaz ve `dict/<lang>/index.ts`'e ekle.
6. `metadata`: `export async function generateMetadata() { return { title: getDict(await getLang()).… } }`.

## Cache Components / Suspense kuralı

`cacheComponents: true`. İstek verisi (çerez, oturum, `searchParams`, dinamik `params`, Supabase çağrısı,
`new Date()`) **yalnız bir `<Suspense>` sınırının içinde** okunur; aksi halde derleme "blocking route" hatası verir.
- `lib/supabase/server.ts` `createClient()` çerezi okur ve `io()` çağırır (supabase-js'in `Date.now()`u için).
- Dinamik parametreli sayfada `params`'ı sayfa gövdesinde değil, Suspense'li alt bileşende `await` et.
- Kök parametre (`lang`) her yerde `getLang()` ile okunur (Suspense gerekmez).
- İstemci bileşeninde `usePathname`/`useSearchParams` → bileşeni Suspense ile sar, yedeği hook'suz sürüm olsun.
- Halka açık katalog için ileride `'use cache'` + `cacheLife` düşünülebilir (çerezsiz istemciyle).

## Veri katmanına yeni yöntem ekleme

1. `data/types.ts`: dönüş tipini **RPC/görünüm çıktısıyla birebir** (snake_case) ekle.
2. `data/source.ts`: `DataSource`'a yöntemi ekle, üstüne yorum: `rpc('…', {…})` ya da tablo/görünüm.
3. `data/supabase/source.ts`: `const sb = await db(); unwrap(await sb.rpc(…))`; numeric alanları `map.ts`'teki
   bir eşleyiciden geçir (`num`, `numOrNull`) — dize gelebilir.
4. `data/fixtures/source.ts`: en azından `throw new DataError("unavailable")` (ya da gerçek sabit veri).
5. Sunucu eylemi: `actions/<özellik>.ts` → `return attempt(() => data().yeniYontem(…))`.
6. Tipleri yenile: arka uç değişince `npm run types` (`../supabase/types/database.types.ts` → `src/lib/`).

## Hata çevirisi

- RPC hataları `error.message`'ta makine kodu taşır (`rate_limited`, `not_participant`, `invalid_input` …).
  `data/supabase/errors.ts` → `toDataError()` hepsini `DataError(code, details)`'e çevirir; Auth hataları `error.code`.
- Eylemler `Result<T>` döndürür: `{ ok:false, error:"rate_limited" }`. Arayüz: `errorText(t.errors, res.error)`.
- Yeni kod → `dict/<lang>/errors.ts`'e üç dilde **ekle**. Bilinmeyen kod genel mesaja düşer.

## Form kalıbı

İstemci bileşeni + `useActionState(eylem, { status: "idle" })`; eylem `FormData` alır, alan hatalarını
`{ status:"error", fields:{alan:true}, code }` olarak döndürür, başarıda `redirect()`. JS olmadan da gönderilir.
Alanlar `components/ui/form.tsx` (`Field`, `Input`, `Select`, `Textarea`, `InputWithSuffix`); hata `ErrorState`.
Örnekler: `components/auth/forms.tsx`, `components/trade/rfq-form.tsx`.

## Kimlik ve oturum

- `getContext()` (`data/index.ts`) = `my_context()` istek başına bir kez: `profile`, `company`, `unread_messages`.
- Rol: `ctx.profile?.role` (`buyer` | `supplier` | `admin`), şirket türü `ctx.company?.kind`.
- `proxy.ts`: oturumsuz kullanıcı `PROTECTED` yollarda `/[lang]/ingresar?next=…`'e; profili olmayan
  `/[lang]/registro/completar?next=…`'e gider (çerez `trato_onb` = kullanıcı kimliği; my_context'i her istekte çağırmamak için).
- Service role (`lib/supabase/admin.ts`) yalnız kullanıcı istemcisiyle taraf denetimi yapıldıktan sonra.

## Realtime

Tarayıcı istemcisi `lib/supabase/browser.ts` (oturum çerezden). Örnekler: `components/shell/live-sync.tsx`
(konuşmalar → `router.refresh()`), `components/chat/thread-view.tsx` (mesaj INSERT/UPDATE, teklif UPDATE).
Yayında olan tablolar: messages, conversations, notifications, orders, order_events, payments, quotes.

## Sonraki ajanlar için bağlantı noktaları

| Ekran | Yer | Durum |
|---|---|---|
| Tedarikçi ürün yönetimi | `/[lang]/proveedor/productos` | üst çubukta "Mis productos" bağlantısı hazır; sayfa yok |
| Teklif oluşturma (send_quote) | `/[lang]/mensajes/[id]/cotizar` | sohbette tedarikçiye "Enviar cotización" düğmesi bu adrese bağlı |
| Talebe yanıt (start_conversation_from_rfq) | `/[lang]/solicitudes` satırları | tedarikçi için eylem yok; `rfq_board.quoted_by_me` hazır |
| Sipariş ayrıntısı / ödeme (advance_order, report_payment, confirm_payment) | `/[lang]/pedidos` | liste + çizelge var; eylem yok |
| Bildirimler | `my_context.unread_notifications` | sayaç geliyor, arayüz yok |

## Doğrulama komutları

```
npm run typecheck        # next typegen && tsc --noEmit
npm run lint
npm test                 # çeviri birim testi (SDK taklitli)
npm run build
npm run dev              # 3100 (ya da PORT=…)
node scripts/e2e.mjs     # uçtan uca (gerçek Chrome + yerel Supabase)
node scripts/shots.mjs   # ekran görüntüleri → ../docs/shots (ad=/yol@comprador ile girişli)
node scripts/contrast.mjs /es /es/producto/…   # AA kontrast
node scripts/overflow.mjs /es 390              # yatay taşma avcısı
```
