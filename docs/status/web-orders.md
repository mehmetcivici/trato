# Web — teklif oluşturma + sipariş/ödeme akışı (orders ajanı) — 5 Ara 2026

## Yapılanlar
- **Teklif formu** `/[lang]/mensajes/[id]/cotizar` (yalnız konuşmanın tedarikçisi): kalem tablosu (kendi ürününden seç → açıklama,
  birim, miktara göre kademe fiyatı, ambalajdan m³ otomatik; elle değiştirilebilir, "liste fiyatını kullan"; serbest kalem),
  incoterm (CFR/CIF'te navlun zorunlu), çıkış/varış limanı, süre (ürünlerin en uzun termini), geçerlilik, ödeme şartı (5 hazır +
  serbest; teklife alıcının dilinde yazılır, önizleme gösterilir), not; canlı toplam/m³ + 40HC çubuğu (%); `?solicitud=` ya da
  sohbetteki açık talep → `rfq_id`. Dar ekranda kalem kartları, gönder düğmesi altta sabit. `send_quote` → sohbete dönüş.
- Teklif kartında tedarikçiye **Geri çek** (`withdraw_quote`), kabul edilen teklifte sipariş bağlantısı `/pedidos/<TRT-no>`.
- **Talep panosu**: tedarikçiye satır başına "Cotizar" (`start_conversation_from_rfq` + konuşmada yoksa `kind='rfq'` mesajı → form),
  `quoted_by_me` → "Cotizada · Ver conversación". Alıcıya "Mis solicitudes" sekmesi (her durum, gelen teklifler, konuşma bağlantıları)
  ve talep detayı `/solicitudes/[id]` (çeviri + orijinal `<details>`) — kapsam daraltılmadan önce bitmişti, bağlı.
- **Sipariş detayı** `/[lang]/pedidos/[id]` (id ya da sipariş no; RLS: yalnız iki taraf, yabancıya "bulunamadı"): başlık (no, karşı
  taraf, toplam/ödenen/kalan + çubuk), `OrderTimeline`, eylem paneli (role göre yalnız geçerli düğmeler), teklif kalemleri, geçmiş
  (not + imzalı ek bağlantısı), ödemeler (onay durumu + dekont), rota şeridi + koşullar, sevkiyat (gemi/BL), ortak konteyner, değerlendirme.
  Eylemler: proforma (dosya zorunlu, `docs/<order_id>/…`), üretim/hazır/yüklendi (gemi+BL zorunlu, ek isteğe bağlı)/gümrük;
  ödeme bildir (yöntem + yönteme özel güvenlik notu + platform notu, tutar kalan ile ön dolu, referans, dekont), onayla; teslim;
  değerlendirme (yalnız delivered); iptal (`<dialog>`, not zorunlu). Mobilde düğmeler altta sabit, formlar alttan katman.
- **Konteynere bağla** (alıcı): aynı rota açık konteynerler, siparişin m³'ü ile `reserve_container_slot(p_order)`; bağlıysa çubuk + kesim/ETD/ETA + "Liberar".
- **Realtime**: `orders` + `order_events` → `router.refresh()` (detay ve liste).
- **Sipariş listesi**: role göre karşı taraf etiketi, süzgeç (Tümü / eylem bekleyen / süren / teslim / iptal, sayılı), eylem bekleyenler üstte, "sıradaki adım".
- **Yazdırma** `/pedidos/[id]/imprimir`: A4 `@page`, kabuk yazdırmada gizli, "platform kaydıdır, fatura değildir" notu (daraltmadan önce bitmişti).

## Ortak dosyalara eklemeler
`data/types.ts` (QuoteDraft…OrderDetail, MyRfq — sona), `data/source.ts` (declaration merging bloğu), `data/supabase/source.ts` +
`fixtures/source.ts` (`...orderMethods` / `...orderFixtures`), `dict/*/index.ts` (`quotes`), `dict/*/errors.ts` (14 kod),
`dict/*/messages.ts` (`chat.system.quote_withdrawn`), `trade/system-text.ts` (quote_withdrawn), `trade/rfq-row.tsx` (isteğe bağlı
`href`, `action`, `RfqHeader withAction`), `chat/thread-view.tsx` (Geri çek + sipariş bağlantısı), `solicitudes/page.tsx` (eylem sütunu, sekme).
Kendi dosyalar: `actions/{orders,quotes}.ts`, `data/{supabase,fixtures}/orders.ts`, `components/orders/*`, `dict/*/{orders,quotes}.ts`, sayfalar.

## Doğrulama
- `tsc --noEmit` exit 0; `eslint` (kendi dosyalarım + betik) 0 hata.
- `BUYER=importadora-lara-hogar@trato.test SELLER=seferihisar-zeytin@trato.test node web/scripts/e2e-orders.mjs` → **25/25 PASS**
  (BASE `http://localhost:3100`; 127.0.0.1'de Next dev HMR reddedilir, sayfa hidrate olmaz). Varsayılan hesaplar (comprador@/proveedor@)
  bu oturumda hız sınırlarına takıldı: `rfq_insert` 10/gün ve `send_quote` 30/saat (arka uç beklendiği gibi `rate_limited`).
  Adımlar: arayüzden talep → panodan "Teklif ver" (kind=rfq mesajı, form talebe bağlı) → form: 300 adet MOQ kademesi 28,5 $ / 2,25 m³,
  1200'e çıkınca 27 $ / 9 m³ otomatik; serbest kalem; CFR + 2.900 navlun → canlı toplam $35.405,00, 40HC %13,2 → `send_quote`
  (rfq_id, 2 kalem, DB toplamı aynı) → alıcı "Mis solicitudes"ta 1 teklif → sohbette kabul → TRT-26-000042, talep awarded →
  geçerli eylemler (alıcıda ödeme/teslim yok; tedarikçide yalnız proforma + iptal) → yabancı alıcı ve tedarikçi: sayfa "bulunamadı",
  RLS 0 satır, `advance_order` → not_participant → proforma PDF (imzalı URL 200) → Zelle %30 + dekont (onaysızken ödenen 0) →
  onay: ödenen $10.621,50 / kalan $24.783,50 → üretim → hazır → kalan havale (tutar kalanla ön dolu) + onay: kalan $0 →
  yüklendi (boş gemi/BL reddi, ek) → gümrük → teslim (tedarikçide düğme kalmaz; RPC delivered→in_customs `invalid_transition`)
  → değerlendirme 5/5 (puansız reddi; ikinci `already_reviewed`) → 9 olay → liste süzgeçleri → yazdırma (taraflar, kalemler,
  toplam, not; print'te kabuk gizli) → ikinci sipariş: MER-LAG-0003'e 2,5 m³ bağlama (43,2→45,7) → iptal (not zorunlu, pay
  cancelled, container_id null) → teklif kartında "Geri çek". Karşı tarafta her durum değişimi yeniden yüklemesiz 0,6–1,2 sn.
- Ekran görüntüleri: `docs/shots/web-orders-{quote,order-buyer,order-supplier}-{390,1440}.png`.

## Bilinen sınırlar / doğrulanmayan
- `payments` Realtime yayınında değil: durum değiştirmeyen ek ödeme karşı tarafa yeniden yüklemeyle düşer (e2e'de reload ile sınandı).
- PDF sayfa sayısı betikte ölçülemedi (sıkıştırılmış nesneler); A4 düzeni yalnız ekran/print medyasıyla bakıldı.
- 40HC hacmi teklif formunda sabit 68 m³ (reference_data ile aynı; yalnız gösterim). Dekont görselleri küçültülmeden yüklenir (≤25 MB).
- Talep detayında çeviri yolu (`translations` dolu) gerçek çeviriyle denenmedi (ANTHROPIC_API_KEY yok).
