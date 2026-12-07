# Uygulama — teklif, talebe yanıt, sipariş eylemleri (app-orders) — 5 Ara 2026

Kapsam yönetici talimatıyla daraltıldı: konteynere bağlama arayüzü, alıcının "taleplerim" görünümü,
talep detayında çeviri geçişi ve masaüstü klavye incelikleri (Enter ile yeni kalem) **yapılmadı**
(depo katmanında `watchMyRfqs`, `releaseOrderSlot`, `reserveSlot(orderId)` hazır; arayüz yok).

## Yapılanlar
- **Teklif formu** `features/quotes/` (`/mensajes/:id/cotizar[?rfq=]`): telefonda/tablette tam bölme, masaüstünde
  sohbetin yanında (liste gizlenir). Kalem: kendi ürününden seç (açıklama es, birim, MOQ, miktara göre kademe
  fiyatı, paketlemeden m³; elle değiştirilebilir, "Usar precio de escala" geri alır, MOQ altı uyarısı) ya da serbest
  kalem; incoterm (CFR/CIF'te navlun + varış zorunlu), çıkış/varış limanı, üretim günü, geçerlilik (gün → tarih),
  ödeme şartı (web'deki 5 hazır seçenek, teklife **es** metni yazılır, + serbest), not, talebe bağlama; canlı
  toplam USD + m³ + "% de un 40HC" (konteyner çubuğu imzası); ⌘/Ctrl+Enter gönderir. Mantık `quote_form_model.dart`
  (arayüzden bağımsız, birim testli). `send_quote`; kartta tedarikçiye `withdraw_quote`; navlun satırı; CFR/CIF
  toplamında varış limanı; `quote_withdrawn` sistem satırı; sohbette `kind='rfq'` kartı.
- **Talebe yanıt**: talep detayında tedarikçiye "Cotizar" → `start_conversation_from_rfq` (+ yoksa `kind='rfq'`
  mesajı, web ile aynı) → form talebe bağlı; `quoted_by_me` → "Cotizada" etiketi.
- **Sipariş eylemleri** `features/orders/order_actions.dart` (görünürlük tablosu web `flow.ts` ile aynı): tedarikçi
  proforma (belge zorunlu), ödeme onayı (satır başına), üretim/hazır, yüklendi (gemi + BL zorunlu, belge isteğe
  bağlı), gümrük; alıcı ödeme bildir (yöntem, tutar, referans, dekont; saldo varsa ek ödeme), teslim aldım,
  değerlendirme (1–5 + yorum); iki taraf yükleme öncesi iptal (zorunlu not). Hatalar `describeError`.
  Belgeler kartı + "Ver comprobante" imzalı URL (`url_launcher`). Ödenen/saldo. Liste: "Requieren su acción" üstte.
- **Dosya**: `doc_picker.dart` — `file_picker` (`pickFile`, pdf/jpg/png/webp), görsel `Isolate.run` içinde
  `image` ile ≤1600 px JPEG (EXIF yönü), PDF olduğu gibi, 25 MB sınırı; yükleme `HttpClient` ile 64 KB parçalar
  (gerçek ilerleme), kopmada `offline` + "Reintentar" (aynı dosya).

## Ortak dosyalarda yalnız ekleme
`domain/models.dart` (Payment.proofPath, Order.containerId/review/pendingPayments/balanceUsd, RfqItem.quotedByMe;
sona OrderReview, QuotableProduct, QuoteDraft(Item), RfqQuoteRef, MyRfq, UploadFile) · `data/repositories.dart`
(Messaging: startConversationFromRfq, sendQuote, withdrawQuote, quotableProducts; Rfq: watchMyRfqs, rfqById,
openRfqsForConversation; Order: advanceOrder, reportPaymentWithProof, confirmPayment, submitReview, uploadOrderDoc,
orderDocUrl, releaseOrderSlot — mevcut imzalar değişmedi) · `supabase_backend.dart` (kendi bölümü; `_orderSelect`'e
`container(id,code,cutoff_date)` + `reviews(...)`) · `fixture_backend.dart` + `fixture_data.dart` (tedarikçi bakışı
verisi `co-llanos`, rol süzgeci; alıcı verisi ve sipariş numarası değişmedi) · `state/providers.dart` sonu ·
`l10n/errors.dart` + `errors.*.arb` (file_too_large, unsupported_file, upload_failed, order_not_delivered,
already_reviewed) · `app/router.dart` (`cotizar` alt rotası, `composing`) · `app/shell.dart` (1 satır: sohbet alt
rotalarında alt çubuk gizli) · `ui/signature/quote_card.dart` (`onWithdraw`, navlun). Yeni ARB: `quotes`, `orders`.

## Doğrulama
`dart analyze lib test` → benim dosyalarımda sorun yok (kalan 2 uyarı başka ajanların testlerinde) ·
`dart run tool/l10n_merge.dart --check` → 638 anahtar, güncel · birim 8 (`quotes_form_model_test`), widget 7
(`orders_actions_test` 5: rol tablosu + tedarikçi ödeme onayı + alıcı dekontlu bildirim/kopma-tekrar;
`quotes_form_test` 2), golden 6 (`docs/shots/app-quote-form-{phone,desktop}`, `app-order-buyer-{phone,desktop}`,
`app-order-supplier-{desktop,tablet}`; açıp baktım, masaüstü kalem satırı düzeltildi).
**Bütünleşme** `test/integration/orders_flow_integration_test.dart` (gerçek yerel Supabase, 11/11 PASS, ~8 sn):
yeni alıcı+tedarikçi → taslak test ürünü + 2 kademe → alıcı talep → tedarikçi talepten konuşma (2. çağrı aynı id,
tek rfq mesajı) → CFR teklif (ürün + serbest kalem; toplam 5.280 = istemci hesabı, m³ sunucuda 4,25+1,5) → alıcıya
Realtime; panoda quoted_by_me + quote_count → yetki kodları (not_supplier, invalid_valid_until) → kabul (talep
awarded) + tedarikçide Realtime; invalid_transition ×3, order_not_payable → PDF yükle (ilerleme 1,0) → proforma_sent
alıcıda Realtime, imzalı URL 200 + aynı bayt → 2000 px PNG → 1600×960 JPEG dekont → payment_reported tedarikçide
Realtime → onay (paid_usd, saldo; ikinci onay payment_already_confirmed) → yabancı ek yolu invalid_attachment →
üretim → hazır → yüklendi (gemi/BL) → yükleme sonrası iptal reddi → gümrük (her adım alıcıda Realtime) → teslim
(tedarikçide Realtime) → order_not_delivered/invalid_rating/already_reviewed; olay kaydı tam 9 durak → iptal akışı.

## Doğrulanmayan / not
- Derleme yok (disk): `file_picker` platform davranışı (macOS/iOS/Android/Windows seçici) ve `url_launcher` hiç
  çalıştırılmadı; testlerde seçici `DocPicker.override` ile taklit. macOS sandbox'ta seçici için
  `com.apple.security.files.user-selected.read-only` yetkisi gerekir — **eklemedim** (entitlements ortak).
- `payments` Realtime yayınında değil: ilk bildirim olay ürettiği için canlı düşer, ek (kısmi) ödeme bildirimi
  tedarikçiye ancak yenilemede gelir (arka uç notu). Sohbet yazma ipucu tedarikçi bakışında "el proveedor" diyor
  (mevcut bileşen, dokunmadım). Bütünleşme testi herkese açık panoya 1 talep yazar (test içinde awarded olur).
