# web/src doğruluk incelemesi (salt-okunur) — 6 Ara 2026

Kapsam: `web/src/**` (actions, data, app sayfaları + api, components, lib, i18n yardımcıları, proxy.ts).
Hiçbir proje dosyası değiştirilmedi; derleme/sunucu/db reset/commit yok. Canlı doğrulama yalnız zararsız GET
(localhost:3100) ve anonim anahtarla Realtime aboneliği (yazma yok). Güvenlik bulguları (docs/status/security.md)
tekrarlanmadı.

Not: inceleme sırasında başka ajanlar dosya değiştiriyordu (thread-view, bell, live-sync, app-shell, page.tsx …;
yeni `lib/supabase/browser-lazy.ts`, `*.test.ts`). Aşağıdaki bulgular 6 Ara ~22:00 itibarıyla yeniden kontrol edildi;
o sırada düzelmiş olan (zildeki `console.log("DBG…")`) listeden çıkarıldı.

## Okunan dosyalar

| Klasör | Okunan / toplam | Not |
|---|---|---|
| actions/ | 12 / 12 | tamamı |
| data/ | 11 / 22 | index, types, source, storage, supabase/{account,errors,map,orders,source,supplier} tam; account-types kısmen; fixtures/ (8) ve yeni errors.test.ts okunmadı |
| lib/ | 16 / 28 | supabase/{server,browser,admin,env,proxy-session}, public-data, guide, request, prefs, seo, safe-path, translate, fx-refresh, markdown, guide-slugs, cx; database.types.ts yalnız grep ile karşılaştırıldı; testler/*.mjs ve yeni browser-lazy.ts okunmadı |
| i18n/ | 6 yardımcı / 6 + errors sözlüğü (3) | config, format, l10n, index, labels, errors.ts; errors sözlükleri migration'lardaki kodlarla otomatik karşılaştırıldı; diğer 46 sözlük dosyası okunmadı |
| proxy.ts | 1 / 1 | |
| config/ | 1 / 2 | brand.ts (regions.ts okunmadı) |
| components/ | 68 / 69 | yalnız sonradan eklenen supplier/product-rules.test.ts okunmadı |
| app/ | 39 tam + 1 kısmen / 42 | design/page.tsx kısmen; globals.css, icon.svg kod değil |

Toplam: ~153 / 235 dosya (sözlük, fixture ve test dosyaları dışarıda kaldı).

---

## Yüksek

### Y1. Sohbet Realtime kanalı hiç çalışmıyor: `quotes` tablosu yayında değil
- Yer: `components/chat/thread-view.tsx:135-163`
- Senaryo: `quotes` tablosu `supabase_realtime` yayınında yok (`20261205000009_storage_realtime.sql:54` yalnız
  messages, conversations, notifications, orders, order_events, shared_containers; sonra payments eklendi). Aynı
  kanalı birebir taklit eden abonelikte sunucu `{"status":"error","extension":"postgres_changes","message":"Unable to subscribe ... table: quotes"}`
  döndü ve kanal için "Subscribed to PostgreSQL" onayı hiç gelmedi; yalnız messages dinleyen kanalda geldi.
  Yani aynı kanaldaki mesaj INSERT/UPDATE dinleyicileri de ölü:
  - Açık sohbette karşı tarafın mesajı anında düşmüyor; yalnız LiveSync'in `conversations` olayı → `router.refresh()` ile geliyor.
  - `markReadAction` gelen mesajda hiç çağrılmıyor (yalnız ilk açılışta): kullanıcı sohbetteyken okunmamış rozeti artıyor.
  - Çeviri yamaları (messages UPDATE) gelmiyor.
  - `subscribe()` hata sessiz kalıyor.
```ts
.on("postgres_changes",
  { event: "UPDATE", schema: "public", table: "quotes", filter: `conversation_id=eq.${conversationId}` },
  () => refreshSoon())
.subscribe();
```
- Düzeltme: `quotes` dinleyicisini kaldır (teklif değişiklikleri zaten `system_message` INSERT'iyle geliyor,
  rpc_trade.sql:158,162,184) ya da `quotes`'u yayına ekle. `subscribe((s, err) => …)` ile `CHANNEL_ERROR` yakalanıp `router.refresh()`'e düşülmeli.

### Y2. 1000 mesajdan uzun sohbette en yeni mesajlar ekrandan kayboluyor
- Yer: `data/supabase/source.ts:287`
- Senaryo: Supabase `max_rows = 1000` (`supabase/config.toml:18`). Mesajlar sınırsız ve **artan** sırayla
  çekiliyor; PostgREST ilk 1000'i (en eskileri) döndürüyor. 1001. mesajdan sonra sohbet sayfası yenilendiğinde
  (ya da `router.refresh()` sonrası) en yeni mesajlar görünmüyor; kullanıcının az önce gönderdiği mesaj yalnız
  oturum içi `live` durumunda kalıyor, sayfa yeniden açılınca kayboluyor. Teklif kartları (`quote_id`) da
  bu mesajlardan türetildiği için son teklif kartı ve "Aceptar" düğmesi de kaybolur.
```ts
const [cos, msgRows] = await Promise.all([
  companies([cpId]),
  sb.from("messages").select("*").eq("conversation_id", id).order("created_at"),
]);
```
- Düzeltme: `.order("created_at", { ascending: false }).limit(200)` ile son N mesajı al, istemcide ters çevir;
  daha eskisi için "önceki mesajlar" sayfalaması (`lt("created_at", ilk)`).

---

## Orta

### O1. Talep miktarı/hedef fiyat dil gözetmeden ayrıştırılıyor; geçersiz fiyat sessizce siliniyor
- Yer: `actions/rfqs.ts:19, 33` (form `lang` gönderiyor ama ayrıştırmada kullanılmıyor)
- Senaryo: en dilinde miktar "1,000" → `"1.000"` → **1** adet; "2.5" → **25**. Hedef fiyat "1.250,50" (es) ya da
  "1,250.50" (en) → `"1.250.50"` → NaN → `|| null` ile alan sessizce boşalıyor, kullanıcı hata görmüyor.
```ts
const qty = Number(String(formData.get("qty") ?? "").replace(/\./g, "").replace(",", "."));
...
target_price_usd: target ? Number(target.replace(",", ".")) || null : null,
```
- Düzeltme: `parseDecimal(raw, lang)` (components/supplier/product-rules.ts) kullan; NaN ise `errors.qty`/`errors.target` döndür.

### O2. Ağ hatasında sunucu eylemi geçişleri sayfayı hata sınırına düşürüyor; ödeme bildirimi tekrarında çift kayıt
- Yer: `components/orders/order-actions.tsx:101-116, 123-128, 139-153, 158-164, 173-178, 187-193`;
  `container-panel.tsx:49-60`, `trade/reserve-slot.tsx:42-47, 94-104`, `withdraw-quote.tsx:21-27`,
  `rfq-quote-button.tsx:33-37`, `chat/thread-view.tsx:407-414`, `admin/queue.tsx:69-75`; `actions/orders.ts:30-38`
- Senaryo: Bağlantı koparsa sunucu eylemi reddedilir; `startTransition(async …)` içindeki reddedilme en yakın hata
  sınırına gider ve `[lang]/error.tsx` bütün sipariş sayfasının yerini alır. Dekont `uploadOrderDoc` ile zaten
  yüklenmiştir. İlk istek sunucuya ulaştıysa kullanıcı tekrar denediğinde `report_payment` (idempotans anahtarı yok)
  ikinci bir ödeme satırı yazar; tedarikçi iki ödeme görür.
```ts
start(async () => {
  ...
  const res = await reportPaymentAction({ order_id: orderId, method, amount_usd: ..., proof_path: up.path });
  if (!res.ok) return fail(res.error);
```
- Düzeltme: eylem çağrılarını `try/catch` ile sarıp `fail("network")` göster; `report_payment`'a istemci üretimli
  `client_id` (benzersiz kısıt) ekle.

### O3. Sipariş listesi: olaylar 1000 satırda kesiliyor, en yeni olaylar düşüyor; sayfalama yok
- Yer: `data/supabase/source.ts:359-364`
- Senaryo: Tüm siparişlerin olayları tek sorguda **artan** sırayla çekiliyor; toplam olay 1000'i geçince (≈120+
  sipariş × 8 olay) en yeni olaylar düşüyor → `/pedidos` çizelgesinde son siparişler eski durakta görünüyor.
  Ayrıca `.in("order_id", ids)` ve `.in("id", quote_ids)` URL'i her siparişte ~37 karakter büyüyor; siparişler
  de 1000'de kesiliyor.
```ts
const orders = (unwrap(await sb.from("orders").select("*").order("created_at", { ascending: false })) as R[]).map(mapOrder);
...
sb.from("order_events").select("*").in("order_id", ids).order("created_at"),
```
- Düzeltme: siparişleri `range()` ile sayfala, olayları yalnız o sayfanın kimlikleri için çek (ya da tek RPC/görünüm).

### O4. BCV kuru %20'den fazla oynayınca güncelleme kalıcı olarak kilitleniyor
- Yer: `lib/fx-refresh.ts:53-55`
- Senaryo: Sapma her zaman **son kayıtlı** kura göre ölçülüyor ve geçersiz kılma yolu yok. Cron birkaç hafta
  çalışmazsa ya da bir devalüasyonda resmi kur %20'yi aşarsa, sonraki her çalıştırma `422 fx_out_of_range` döner;
  eski kur sonsuza dek kalır ve tüm Bs. "puesto en Venezuela" tutarları (estimate_landed_cost) eski kurla hesaplanır.
```ts
if (previous !== null) {
  const dev = Math.abs(rate / previous - 1);
  if (dev > FX_MAX_DEVIATION) return { status: 422, body: { error: "fx_out_of_range", rate, previous, ... } };
```
- Düzeltme: son kaydın yaşına göre eşik genişlet (ör. gün başına +%2) ya da aynı değer art arda N kez gelince kabul
  et; reddi izlemeye/uyarıya bağla.

### O5. Noktalı ilk segment proxy'yi atlıyor; her adres 200 ile sayfa açıyor (korunan sayfalar dahil)
- Yer: `app/[lang]/layout.tsx:37-38` (`asLang` geri düşüşü) + `proxy.ts:105` eşleştiricisi `.*\..*`'yi dışlıyor
- Senaryo (canlı doğrulandı): `/wp-login.php`, `/index.html`, `/apple-touch-icon.png` → 200, pazar ana sayfası
  (lang=es). `/x.y/producto/<slug>` → 200 ürün sayfası; `/x.y/mensajes` proxy'nin giriş yönlendirmesi olmadan render ediliyor (veri RLS'le boş, ama 404 yerine kabuk).
```ts
export default async function RootLayout({ children, params }: LayoutProps<"/[lang]">) {
  const lang = asLang((await params).lang);   // "x.y" → "es", 404 yok
```
- Düzeltme: layout'ta `if (!isLang(lang)) notFound()` (cacheComponents ile `dynamicParams=false` kullanılamıyor;
  docs: route-segment-config/dynamicParams.md:25).

### O6. `global-error.tsx` yok; başlıktaki kur/liman okuması hata verirse tüm site çöküyor
- Yer: `components/shell/app-shell.tsx:152` (PortSelectLive), `:203` (FxLine) — catch yok; `app/global-error.tsx` yok
- Senaryo: `fx_rates` boşken (taze kurulum, cron henüz çalışmamış) `getFxRate()` `DataError("unavailable","fx")`
  fırlatıyor (data/supabase/source.ts:145); Supabase anlık erişilemezse `listPorts()` da. AppShell kök düzende;
  `[lang]/error.tsx` kendi düzeninin hatasını yakalamaz (docs file-conventions/error.md:96) → statik yardım
  sayfaları dahil her sayfa Next'in İngilizce, stilsiz varsayılan hata ekranına düşer. (`Nav`, `AccountChip`, FooterFx zaten `.catch` kullanıyor.)
```ts
async function FxLine(...) { const fx = await data().getFxRate(); ... }
const [ports, port] = await Promise.all([data().listPorts(), getDestPort()]);
```
- Düzeltme: ikisine `.catch(() => null)` + yedek görünüm; dile duyarlı `app/global-error.tsx` ekle.

### O7. Gün hesabı UTC'ye göre: Caracas'ta 20:00'den sonra "Hoy/Ayer" ve "cierra en N días" kayıyor
- Yer: `i18n/format.ts:78-84` (`daysBetween`), kullananlar: `app/[lang]/mensajes/[id]/page.tsx:67-70`,
  `components/chat/conversations.tsx:11-17`, `components/trade/container-card.tsx:63`, `app/[lang]/contenedores/page.tsx:156`
- Senaryo: Caracas 21:00 (= ertesi gün 01:00Z): aynı gün 10:00'da yazılan mesaj "Ayer" başlığı alıyor, 20:00 sonrası
  mesajlar ayrı bir "Hoy" grubuna düşüyor (gruplama `created_at.slice(0,10)` UTC, etiket Caracas saatiyle → art arda
  iki aynı tarih başlığı). Konteyner `cutoff_date=2026-12-10`, Caracas 9 Ara 21:00 → `daysBetween` 0 → "bugün kapanıyor" ve kırmızı; kapanış günü 20:00 sonrası −1.
```ts
const t = typeof x === "string" ? new Date(x.length === 10 ? `${x}T00:00:00Z` : x) : x;
return Date.UTC(t.getUTCFullYear(), t.getUTCMonth(), t.getUTCDate());
```
- Düzeltme: `daysBetween(a, b, timeZone)`; tarihleri `Intl.DateTimeFormat("en-CA", { timeZone })` ile YYYY-MM-DD'ye
  çevirip karşılaştır (`locales[lang].timeZone`); gruplama anahtarı da aynı yardımcıdan.

### O8. React 19 form sıfırlaması denetimsiz alanlı formlarda kullanıcı girdisini siliyor
- Yer: `components/trade/rfq-form.tsx:32-79`; `components/auth/forms.tsx:22-31, 79-88, 118-155`; `components/account/forms.tsx:45-67, 93-158, 168-172`
- Senaryo: react-dom 19.3.1 her form eyleminden önce `requestFormReset` çağırıyor (react-dom-client.development.js:9341).
  Talep formunda başlık 3 karakter → sunucu `{status:"error"}` → başlık, ayrıntı, miktar, hedef fiyat, tarih boşalır;
  onboarding'de tek alan hatası → ad, şirket, il, şehir, telefon silinir; BuyerCompanyForm geçersiz website → girilen vergi no/adres kaybolur.
```tsx
<form action={action} noValidate …>
  <Input id="rfq-title" name="title" required … />   // value/defaultValue yok
```
- Düzeltme: product-form/quote-form'daki gibi denetimli alanlar ya da eylem `values` döndürsün, alanlar `defaultValue={state.values?.x}` + `key` ile.

### O9. Çevrimdışı kuyruk: `navigator.onLine` true iken başarısız gönderim sonsuza dek "En cola"
- Yer: `components/chat/thread-view.tsx:116-119, 125-131`; `trade/chat-bubble.tsx:141-155`
- Senaryo: Wi-Fi bağlı ama internet yok (Venezuela'da sık): eylem fetch hatasıyla reddedilir → `queued`. Yeniden deneme
  yalnız `online` olayında ya da yeniden açılışta; tarayıcı zaten çevrimiçi sandığı için olay gelmez, `queued` balonunda
  "Reintentar" de yok → mesaj sayfa yenilenene kadar gitmez.
```ts
} catch {
  // ağ hatası: kuyrukta kalır
  setPending((xs) => upsert(xs, { entry, status: "queued" }));
}
```
- Düzeltme: `queued` için artan aralıklı yeniden deneme + `visibilitychange`/`focus`'ta kuyruğu boşalt; `queued` balonuna da `onRetry`.

### O10. Realtime yeniden bağlanınca kaçan olaylar için tazeleme yok
- Yer: `components/shell/live-sync.tsx:16-32`, `components/orders/order-live.tsx:22-31`, `components/notifications/bell.tsx:66-83`
- Senaryo: Bağlantı 2 dk kopuyor; bu sürede gelen mesaj, sipariş durumu ve bildirim olayları kayboluyor (realtime-js
  yeniden katılınca geçmişi oynatmaz). `subscribe` durumu dinlenmediği için liste, rozet ve sipariş sayfası bir sonraki olaya kadar eski kalıyor.
- Düzeltme: `.subscribe((s) => { if (s === "SUBSCRIBED" && joinedBefore) router.refresh(); })` + `online`/`visibilitychange`'te `router.refresh()`.

### O11. Var olmayan tedarikçi vitrini 200 + indekslenebilir (soft 404)
- Yer: `app/[lang]/proveedores/[slug]/page.tsx:67-80`, metadata `:27`
- Senaryo (canlı): `/es/proveedores/no-existe-xyz` → 200, `robots` meta yok; silinen/adı değişen slug'lar arama motorunda "Proveedor no encontrado" olarak kalır.
- Düzeltme: `if (!s) notFound()` (ya da metadata'da `robots: { index: false }`).

### O12. Tedarikçi vitrini en çok 48 ürün; sayaç toplamı gösteriyor
- Yer: `app/[lang]/proveedores/[slug]/page.tsx:86, 191`
- Senaryo: 60 ürünlü tedarikçide başlık "60", liste 48 kart; kalan 12 ürüne vitrinden ulaşılamıyor.
```ts
db.listProducts({ supplier: s.id, dest_port: destPort, sort: "newest", limit: 48 }),
<span ...>{rows[0]?.total_count ?? 0}</span>
```
- Düzeltme: `?pagina=` + `offset` ya da `total_count > rows.length` ise "tümünü gör".

### O13. Kategori sayaçları ve ana sayfa toplamı 1000 etkin üründe kesiliyor
- Yer: `data/supabase/source.ts:125-139` (kullanım: `app/[lang]/page.tsx:84, 113, 129`)
- Senaryo: Sayım için tüm etkin ürünlerin `category_id`'si sınırsız çekiliyor; `max_rows=1000` yüzünden 1000'i aşan
  katalogda kategori sayıları ve ana sayfadaki "Productos N" toplamı eksik (en çok 1000) görünür. Şu an tohum küçük; büyüyünce sessizce yanlışlaşır.
```ts
sb.from("products").select("category_id").eq("status", "active"),
```
- Düzeltme: sayım RPC'si/görünümü (`group by category_id`) ya da `count: "exact", head: true` ile kategori başına sayım.

---

## Düşük

### D1. "Tümünü okundu yap" / tek bildirim iyimser güncellemesi hata durumunda geri alınmıyor
- Yer: `components/notifications/bell.tsx:108-114`, `list.tsx:45-51` (tek: bell.tsx:100-104, list.tsx:66-70)
- Senaryo: Eylem `{ok:false}` dönerse sonuç okunmuyor; `allKey === key` kaldığı için yenilemeden sonra da sayaç 0, veritabanında bildirimler okunmamış.
- Düzeltme: `const r = await …; if (!r.ok) setAllKey(null)` (aynı şekilde `readIds`'ten çıkar).

### D2. `parseNum` "0.580"yi binlik sayıyor (580 USD)
- Yer: `components/orders/num.ts:12`
- Senaryo: Teklif formunda es/tr birim fiyat "0.580" → `/^\d{1,3}(\.\d{3})+$/` eşleşir → 580. Aynı girdi ürün formundaki `parseDecimal` ile 0,58 (orada `int !== "0"` koşulu var).
- Düzeltme: `int !== "0"` koşulunu ekle ya da `product-rules.parseDecimal`'ı ortak kullan.

### D3. Hesaplayıcının ilk değeri es/tr'de 10 katına çıkabiliyor
- Yer: `components/trade/landed-calculator.tsx:38, 45`
- Senaryo: `String(initial.qty)` "12.5" üretir; es/tr ayrıştırması noktayı silip 125 yapar, açılışta 125 için istek gider ve sunucunun doğru sonucu ezilir (şema kesirli MOQ'ya izin veriyor; tohumda yok).
- Düzeltme: `toInput(initial.qty, lang)` + `parseNum`.

### D4. Teklif kartı / proforma / yazdırma: satır toplamı ile RPC toplamı 1 sent ayrışabiliyor
- Yer: `components/trade/quote-card.tsx:37, 91`; `app/[lang]/pedidos/[id]/page.tsx:295, 326`; `pedidos/[id]/imprimir/page.tsx:70, 159`
- Senaryo: DB `total_usd = Σ round(qty*price,2) + freight` (numeric, triggers.sql:75). Kart ara toplamı yuvarlamadan topluyor
  (3 × 0,335: kart $1,00, DB $1,01); proforma kayan noktayla yuvarlıyor (50 × 0,1003: JS 5,01, DB 5,02). "Subtotal + Flete" ≠ "Total".
- Düzeltme: ara toplamı `total_usd - freight_usd` olarak göster ya da satır tutarını RPC'den al.

### D5. Ana sayfada aralık dışı sayfa yanlış boş durum gösteriyor
- Yer: `app/[lang]/page.tsx:68, 93-94, 188-190`
- Senaryo (canlı): `/es?pagina=50` → "Productos 0", "No hay productos en esta categoría todavía", sayfalama yok (`total_count` boş sonuçtan okunuyor). 2400+ üründe 101+ sayfa bağlantıları `Math.min(100,…)` yüzünden hep 100. sayfayı açar.
- Düzeltme: `page > pages && pages > 0` ise son sayfaya `redirect` (notificaciones:48 kalıbı); bağlantıları aynı sınırla kes.

### D6. Geçersiz kimlikli sohbet/teklif adresi "bulunamadı" yerine hata ekranı
- Yer: `app/[lang]/mensajes/[id]/page.tsx:42`, `mensajes/[id]/cotizar/page.tsx:52`
- Senaryo: `/es/mensajes/abc` → `.eq("id","abc")` 22P02 → `DataError("invalid_input")` fırlar → error.tsx "Reintentar".
- Düzeltme: solicitudes/[id]:48'deki gibi önce UUID denetimi + boş durum.

### D7. `decodeURIComponent(id)` bozuk yüzde kodlamasında atıyor
- Yer: `app/[lang]/pedidos/[id]/page.tsx:52`, `imprimir/page.tsx:58`
- Senaryo: `/es/pedidos/%E0%A4%A` → `URIError` → hata sınırı. Sipariş numaraları kodlama gerektirmiyor.
- Düzeltme: kaldır ya da try/catch ile null.

### D8. `/mensajes`'te sohbet listesi iki kez çekiliyor, `id="h-conv"` iki kez basılıyor
- Yer: `app/[lang]/mensajes/layout.tsx:15`, `mensajes/page.tsx:12`
- Senaryo: layout (masaüstü aside) ve sayfa (mobil) ayrı `<Conversations>` render ediyor; `listConversations()` (cache'siz) iki kez, DOM'da iki `h1#h-conv` → `aria-labelledby` belirsiz.
- Düzeltme: tek örnek (aside'ı yalnız sohbet ekranında gizle) ya da id'yi parametreleştir + `cache()`.

### D9. Tedarikçi dizini/vitrininde canonical ve hreflang yok; `/proveedores` sitemap'te yok
- Yer: `app/[lang]/proveedores/page.tsx:11-14`, `proveedores/[slug]/page.tsx:23-29`, `app/sitemap.ts:19-26`
- Senaryo (canlı): `/tr/proveedores/buldan-ev-tekstili`'de `<link rel="canonical">`/hreflang yok, oysa sitemap bu adresi hreflang alternatifleriyle listeliyor; dizin sayfası sitemap'e girmiyor.
- Düzeltme: iki sayfada `pageMeta({ lang, path: "/proveedores…" })`, sitemap'e `add("/proveedores", …)`.

### D10. Sohbete ürün iliştirme 100 ürünle sınırlı
- Yer: `app/[lang]/mensajes/[id]/page.tsx:82`
- Senaryo: Tedarikçinin 100'den fazla ürünü varsa ve `?producto=` ilk 100'de değilse ek kartı sessizce düşer.
- Düzeltme: `list_products`'ın desteklediği `ids: [attachId]` ile tek ürünü çek.

### D11. `/api/translate` talep dalında kısmi başarı atılıyor ve 10 dk kilitleniyor
- Yer: `app/api/translate/route.ts:109-124`
- Senaryo: es talep: `tr` çevirisi başarılı (faturalandı), `en` `TranslationError("truncated")` → hiçbiri yazılmıyor, `failed.add(memoKey)` → 10 dk `tr` çevirisi de yok.
- Düzeltme: her başarılı hedefi yaz; başarısızlığı dil başına hatırla.

### D12. Hata sözlüğünde karşılığı olmayan RPC/veri kodları (kullanıcı genel mesaj görür)
- Yer: `i18n/dict/{es,tr,en}/errors.ts` — migration'lardaki `raise exception '<kod>'` listesiyle karşılaştırıldı
- Eksik: `supplier_not_found` (start_conversation; `actions/market.ts:26` bunu `?error=supplier_not_found` ile sayfaya taşır),
  `invalid_role`, `invalid_locale`, `invalid_kind`, `invalid_sort`; ayrıca web'in kendi ürettiği `not_found`
  (`data/supabase/errors.ts:22`, PGRST116) ve `order_closed`. Üçü de "Algo salió mal" genel metnine düşer.
- Düzeltme: üç dilde anahtar ekle (en azından `supplier_not_found`, `not_found`).

### D13. `listContainers` sırasız/sınırsız; 1000 tarihsel konteynerden sonra açık konteynerler kesilebilir
- Yer: `data/supabase/source.ts:201-209`
- Senaryo: `container_board` tüm durumları (closed/sailed/arrived/cancelled) döndürüyor, SQL'de `order` yok, sıralama JS'te. Kayıt 1000'i geçince PostgREST'in keyfi 1000'i döner; açık konteynerler listeden düşebilir.
- Düzeltme: `.order("status").order("cutoff_date")` ve varsayılan süzgeç `status in (open, closed)` ya da `limit`.

### D14. `getFxRate` para çifti süzmüyor
- Yer: `data/supabase/source.ts:142-147`
- Senaryo: `fx_rates`'e başka bir çift (ör. USD/TRY) yazılırsa üst çubuk ve altbilgi onu "Bs." olarak gösterir; RPC'ler (`landed_cost.sql:153`) ve `/api/fx/refresh` `base='USD' and quote='VES'` ile süzüyor. Şu an tabloda yalnız USD/VES var (gizli hata).
- Düzeltme: `.eq("base","USD").eq("quote","VES")`.

### D15. Sipariş ekleri için imzalı URL 1 saat; açık bırakılan sayfada bağlantı ölüyor
- Yer: `data/supabase/orders.ts:27, 79-88`
- Senaryo: Sipariş sayfası 1 saatten uzun açık kalırsa dekont/proforma bağlantıları 400 döner; Realtime olayı gelmedikçe sayfa yenilenmez.
- Düzeltme: bağlantıyı tıklamada imzalayan küçük bir eylem/route ya da daha uzun TTL + `order-live` ile periyodik yenileme.

### D16. Logo ve kapak tek "yükleniyor" bayrağını paylaşıyor
- Yer: `components/supplier/company-form.tsx:63, 98` (21:48'deki değişiklikten önce okundu; yeniden doğrulanmadı)
- Senaryo: Logo ve kapak birlikte seçilir, logo önce biter → `onBusy(false)` Kaydet'i açar; kapak bitmeden kaydedilirse `cover_path` eski değerle gider.
- Düzeltme: sayaç ya da resim başına ayrı bayrak.

### D17. Navlun tarihi ISO olarak gösteriliyor
- Yer: `components/trade/landed-cost.tsx:136`
- Senaryo: `freight_as_of` "2026-11-01" olarak çıkıyor; BRIEF "1 nov 2026" biçimini istiyor.
- Düzeltme: `f.date(lc.freight_as_of)`.

### D18. `creditos` bölümünde `aria-labelledby` boşluklu id yüzünden bozuk
- Yer: `app/[lang]/creditos/page.tsx:65-66`
- Senaryo: `id="g-Fotos de productos"` → `aria-labelledby` boşlukla ayrılmış id listesi olarak okunur, etiket çözülmez.
- Düzeltme: `id={`g-${kind}`}`.

---

## Doğrulanamadı

- `.in("order_id", ids)` URL uzunluğu (`data/supabase/source.ts:363-364`): kaç siparişte Kong/PostgREST sınırına (≈8–16 KB) takılacağı denenmedi.
- realtime-js 2.120'de `channel(topic)` aynı adlı kanalı döndürüyor ve `removeChannel` asenkron; StrictMode çift effect'i ya da hızlı yeniden mount'ta ayrılmakta olan kanal geri alınıp hiç yeniden katılmayabilir (kod okumasıyla olası, denenmedi).
- Aynı sekmede çıkış yapıp başka kullanıcıyla giriş (tam yenileme olmadan): tekil `browserClient` Realtime belirtecini eski kullanıcıda tutabilir.
- `product-form.tsx:119-124`: `dutyLookupAction` ağda reddedilirse `loading:true` takılı kalır.
- `image-manager.tsx:69`: art arda iki `add`'de `room` eski `items`'tan hesaplanıyor; 12 görsel sınırı istemcide aşılabilir (sunucu doğruluyor).
- `solicitudes/[id]:155`: rol `company.kind`'dan; şirketsiz admin "Ingresar" düğmesi görür (admin'in şirketsiz olduğu canlıda doğrulanmadı).
- `producto/[slug]:82`: `getContext()` `.catch`'siz; my_context hata verirse ürün sayfası tamamen düşer (tetiklenemedi).
- Çok dilli `about`/`description` alanlarında form sınırı (3×2000 / 3×4000) ile DB jsonb metin sınırı (6500 / 12500) arasındaki pay, `\n` kaçışlarıyla aşılabilir → kısıt ihlali `invalid_input` genel mesajı; bu kombinasyon denenmedi.

## İncelendi, sorun yok

- `use cache` yalnız `lib/public-data.ts` (anon istemci, çerezsiz) ve `lib/guide.ts` (depodaki dosya) içinde; kullanıcıya özel veri paylaşılan önbelleğe girmiyor. `React.cache` kullanımları (`createClient`, `getContext`, `myCompany`) istek kapsamlı.
- Sunucu eylemleri: `attempt()` Next kontrol akışı hatalarını (`digest`) yeniden fırlatıyor; `redirect()` try/catch içinde yutulmuyor.
- `send_message` `client_id` ile tekrar güvenli; Next sunucu eylemleri istemcide sırayla gönderiliyor (outbox sırası korunuyor).
- `listNotifications` aralık dışı sayfada (PGRST103/416) boş sayfa döndürüyor.
- `map.ts` numeric eşlemeleri `database.types.ts` satır tipleriyle uyumlu (quote_items.cbm NOT NULL, rfqs.quote_count var).
- `send_quote` boş dize → `nullif` ile null; web'in `""` göndermesi doğru.
- Doğrulama düşürme tetikleyicileri `is distinct from` kullanıyor; değişmeyen ad/vergi no ile kayıt rozeti düşürmüyor.
- Bileşenlerin kullandığı hata kodları üç dilin sözlüğünde var; bildirim yükü anahtarları tetikleyici çıktılarıyla uyuşuyor.

## Toplam

Kritik 0 · Yüksek 2 · Orta 13 · Düşük 18 · Doğrulanamadı 8.

## Düzeltme durumu (6 Ara 2026)

| Bulgu | Durum | Dosya · kanıt |
|---|---|---|
| Y1 | düzeltildi | Arka uç `quotes`'u yayına ekledi; web: mesaj/teklif ayrı kanal + durum geri çağrısı, retry/backoff, benzersiz konu (`lib/live-channel.ts` + test). `messages`, `quotes`, `shared_containers` yerelde SUBSCRIBED; e2e 8/9 canlı |
| Y2 | düzeltildi | `data/supabase/source.ts` getConversation son 200 (desc+limit+ters) + `has_older`; `?antes=` imleci, Daha eski/yeni bağlantıları (`mensajes/[id]`, `thread-view.tsx`) |
| O1 | düzeltildi | `lib/decimal.ts` ortak kural (Flutter ile aynı) + 44 test; `actions/rfqs.ts` qty/hedef, `errTarget` |
| O2 | düzeltildi | `lib/safe-action.ts` (+test) tüm istemci eylem çağrılarında; `order-actions.tsx` ödeme çift gönderim kilidi + belirsiz durumda tazeleme |
| O3 | kısmen | olay/teklif 50'lik kimlik parçalarıyla, olaylar en yeniden; >1000 sipariş için sayfalama arayüzü ertelendi |
| O4 | düzeltildi | `lib/fx-refresh.ts` `allowedDeviation(yaş)` (%20 + günlük %2, en çok %200) + test, red loglanır |
| O5 | düzeltildi | `[lang]/layout.tsx` geçersiz dil → notFound (/wp-login.php, /index.html 404 denendi) |
| O6 | düzeltildi | `app/global-error.tsx`; `app-shell.tsx` kur/liman `.catch` + yedek |
| O7 | düzeltildi | `i18n/format.ts` `dayKey`/`daysBetween` iş saat dilimi America/Caracas (+test); sohbet günleri izleyici dilinin saat dilimi |
| O8 | düzeltildi | RFQ, giriş/kayıt/onboarding, hesap formları: `values`+`nonce` → `key` + defaultValue (şifre geri dönmez) |
| O9 | düzeltildi | `thread-view.tsx` `createBackoff` (2→60 s) + online/focus/görünür olunca boşaltma + "Reintentar"; e2e 9b geçti |
| O10 | düzeltildi | `startLive`: yeniden katılım/online/uzun gizlilik sonrası tazeleme; gecikmeli tazelemeler `whenOnline` (çevrimdışı tam sayfa yüklemeyi önler) |
| O11 | düzeltildi | `proveedores/[slug]` yok → notFound + noindex |
| O12 | düzeltildi | `?pagina=` 48'lik sayfalama, sayaç toplam |
| O13 | düzeltildi | listCategories tam sayım + 1000'lik aralıklar |
| D1 | düzeltildi | `bell.tsx`, `list.tsx` hata durumunda iyimser güncelleme geri alınır |
| D2, D3 | düzeltildi | `orders/num.ts` → ortak parseDecimal; `landed-calculator.tsx` ilk değer `toInput` |
| D4 | düzeltildi | `lib/money.ts` `lineAmount`/`subtotalOf` (+test) kart/proforma/yazdırmada |
| D5 | düzeltildi | ana sayfa aralık dışı → son sayfaya yönlendirme, en çok 100 sayfa bağlantısı |
| D6, D7 | düzeltildi | UUID denetimi (`mensajes/[id]`, `cotizar`), `safeDecode` (pedidos/[id], imprimir) |
| D8 | kısmen | id zaten ayrıktı; liste `cache()` ile tek çekim |
| D9 | düzeltildi | `pageMeta` (canonical+hreflang) dizin/vitrin; sitemap'e /proveedores |
| D10 | düzeltildi | ek ürün `listProducts({ids})` ile, karşı tarafa süzülü |
| D11 | düzeltildi | `api/translate` talep dalı başarılı dilleri yazar, hatayı dil başına kaydeder |
| D12 | düzeltildi | errors sözlüğü 11 yeni kod (3 dil, 68 anahtar eşit) + `refineError` ayrıntıya göre özgül kod (+test) |
| D13, D14 | düzeltildi | listContainers etkinler tam + sıralı, geçmiş son 50; getFxRate USD/VES süzer |
| D15 | düzeltildi | `order-live.tsx` görünür sekmede 45 dk'da bir tazeleme |
| D16 | düzeltildi | `company-form.tsx` logo/kapak ayrı bayrak |
| D17 | düzeltildi | `landed-cost.tsx` tarih `f.date`; yeni FCL+LCL dökümü "n × 40HC + X m³ LCL" |
| D18 | düzeltildi | `creditos` slug id |
| Doğrulanamadı: aynı adlı kanal | düzeltildi | her açılışta yeni konu adı `${ad}:${sıra}` |
| Doğrulanamadı: dutyLookup takılı | düzeltildi | `product-form.tsx` safeAction |
| Doğrulanamadı: diğerleri | ertelendi | URL uzunluğu (parçalama ile azaldı), aynı sekmede kullanıcı değişimi, image-manager `room`, şirketsiz admin, ürün sayfası `getContext` catch, jsonb sınırı — tetiklenemedi |
| Brief A1 | düzeltildi | demo şifresi sözlükten çıktı; `lib/demo.ts` (server-only, yalnız development). Üretim kanıtı yönetici derlemesinde: `npm run build && grep -rl "Trato2026" .next/static .next/server` boş dönmeli |
| Brief A2 | düzeltildi | `/design` üretimde notFound; "pza"/"juego" → `unitShort`, marka `brand.wordmark`; fixture navlunu backend `landed_calc` ile aynı (+test) |
| Brief C | düzeltildi | teklif/konteyner WhatsApp paylaşımı (`lib/share.ts`), `ContainersLive`, `COT-` numarası (`lib/quote-number.ts`), `rounded-tag`/renk belirteçleri |
| Ertelenen | — | `report_payment` idempotens anahtarı (RPC imzası değişmedi; istemci kilidi var), >1000 sipariş sayfalaması |
