# Uygulama metin incelemesi (es / tr / en)

Salt-okunur inceleme, 2026-12-06. Hiçbir proje dosyası değiştirilmedi; aşağıdakiler uygulanacak yama listesidir.
Metin değişiklikleri golden/widget testlerini etkiler: uygulayan ajan `dart run tool/l10n_merge.dart` +
`tool/update_shots.sh` çalıştırmalı.

## Kapsam ve yöntem

* Okunan: `app/lib/l10n/parts/*.arb` — 33 dosya (11 özellik × 3 dil); üretilmiş `app_{es,tr,en}.arb` parçalarla
  karşılaştırıldı (fark 0). 638 anahtar × 3 dil = 1.914 değer tek tek okundu (yan yana döküm betikle).
* Kod: `app/lib` altında `l10n/gen` hariç 83 Dart dosyası anahtar referansı ve gömülü dizgi için betikle tarandı.
* Web: `web/src/i18n/dict/{es,tr,en}/*.ts` (16 × 3 dosya, 4.319 satır) ~30 terimle grep'lendi; tamamı okunmadı.
* Betikler: `/private/tmp/claude-501/s/217615951836/scratchpad/app-review/arb.py` (+ satır içi kontroller).

## Otomatik denetim sonucu

| Denetim | Sonuç |
|---|---|
| Anahtar sayısı | es 638 · tr 638 · en 638 (küme eşit) |
| Eksik anahtar | 0 |
| Yer tutucu uyuşmazlığı | 0 (140 yer tutuculu anahtar; ad ve sayı üç dilde aynı) |
| ICU çoğul/select | 33 anahtar; select dalları üç dilde aynı; tr'de sayıdan sonra tekil doğru (`{count} gün`, `{count} mesaj`); es/en `=1`/`other` doğru. Sorun yok |
| Başka dilde kalmış değer | 0 (aynı kalanlar marka/kısaltma: WhatsApp, RIF, Incoterm, m³, FOB {port}, BCV…) |
| Kullanılmayan anahtar | **22** (liste aşağıda) |
| Gömülü kullanıcı metni | 0 gerçek ekran metni. Sınırda: `ui/basics.dart:375` `'Ctrl '` (tuş adı), `messages_screen.dart:296` `'(Esc)'`, `price_tag.dart:66` ve `route_strip.dart:37` anlam etiketlerinde `≈` / `→` simgeleri, `messages_screen.dart:366` bilinmeyen sistem olayında ham kod (`return ev;`). Galeri (`/dev/galeria`) ve bölge adları (veri) hariç |

### Kullanılmayan 22 anahtar (lib/ ve test/ içinde referans yok)

`account`: acctDataSaverSynced, acctWhatsappLabel · `auth`: authRequiredTitle · `core`: calcBelowMoq, capacityError
(errContainerFull ile aynı metin), closedLabel, companyTitle, contextTitle, customerSince (değeri "Comprador" — adıyla
uyuşmuyor), daysShort, errorOffline (errOffline ile çift), filterVerified, perUnit, phoneLabel, rfqExpires, rfqQuotes,
sampleLabel, selectOrder, selectRfq, tierColQty · `notifications`: notifOpenFailed, notifTotal.
Öneri: silin ya da kullanın (selectOrder/selectRfq ana-detayın boş sağ bölmesinde yararlı olabilir).

## Öneriler (önem sırasıyla)

Biçim: `dosya · anahtar · dil · eski → yeni · gerekçe`. Dosya yolları `app/lib/l10n/parts/` altındadır.
Yeni değerler eskisinden belirgin uzun değildir (fark parantezde).

### 1. Anlamı yanlış ya da kullanıcıyı yanıltan

1. `supplier.es.arb · supplierVerifNone · es` · "Sin verificar. Los compradores ven la insignia de verificación en su vitrina y productos." → "Sin verificar. Al verificarse, su vitrina y sus productos muestran la insignia." · Doğrulanmamış firmaya "alıcılar rozeti görüyor" diyor; tersi doğru.
2. `supplier.tr.arb · supplierVerifNone · tr` · "Doğrulanmadı. Alıcılar doğrulama rozetini vitrininizde ve ürünlerinizde görür." → "Doğrulanmadı. Doğrulanınca rozet vitrininizde ve ürünlerinizde görünür." · Aynı mantık hatası.
3. `supplier.en.arb · supplierVerifNone · en` · "Not verified. Buyers see the verification badge on your storefront and products." → "Not verified. Once verified, your storefront and products show the badge." · Aynı mantık hatası.
4. `core.es.arb · composerHint · es` · "Escriba en {mine}; el proveedor lo lee en {theirs}" → "Escriba en {mine}; se traduce al {theirs}" · Tedarikçi rolünde (es arayüz) "el proveedor lo lee en español" çıkıyor; rol bağımsız ve kısa. (`messages_screen.dart:645`)
5. `core.en.arb · composerHint · en` · "Write in {mine}; the supplier reads it in {theirs}" → "Write in {mine}; they read it in {theirs}" · Aynı rol hatası (tr zaten "karşı taraf" diyor).
6. `notifications.*.arb · notifSupplierWord / notifBuyerWord` + `features/notifications/notification_text.dart:34-49` · "un proveedor cotizó su solicitud", "bir alıcı teklifinizi kabul etti", "a buyer accepted your quote" başlıkları küçük harfle başlıyor. Öneri (ARB'siz, tek satır): başlığın ilk harfini büyüt — `title = title.isEmpty ? title : title[0].toUpperCase() + title.substring(1);` (en/es'de `{who}` cümle ortasında da geçtiği için kelimeyi büyük yazmak çözüm değil). tr için ayrıca: `notifBuyerWord · tr` · "bir alıcı" → "Alıcı" · tr şablonlarının hepsi `{who}` ile başlar; "Alıcı teklifinizi kabul etti" doğal.
7. Şifre alt sınırı çelişkili: `auth.*.arb · authPasswordHint` "Mínimo 6 caracteres", `authInvalidForm` "(mínimo 6 caracteres)", `errors.*.arb · errWeakPassword` "al menos 6", ama `account.*.arb · acctPasswordShort` "Mínimo 8" (`account_forms.dart:148` 8 denetliyor), web kayıt ipucu `web/src/i18n/dict/es/auth.ts:18` "Mínimo 8", Supabase `config.toml:183` 6. · Ürün kararı gerek; öneri 8 her yerde: authPasswordHint es/tr/en "Mínimo 8 caracteres" / "En az 8 karakter" / "At least 8 characters", authInvalidForm ve errWeakPassword'te 6→8, `auth_screens.dart:107,215` 6→8, Supabase `minimum_password_length = 8`.
8. `errors.es.arb · errRateLimited · es` · "Demasiadas solicitudes seguidas. Espere un momento." → "Demasiados intentos seguidos. Espere un momento." · "Solicitud" arayüzde teklif talebi (RFQ) demek; kullanıcı talep yayınladığını sanır.
9. `errors.en.arb · errRateLimited · en` · "Too many requests in a row. Please wait a moment." → "Too many attempts in a row. Please wait a moment." · Aynı neden ("Requests" = RFQ bölümü).
10. `core.es.arb · demoBody · es` · "Esta versión funciona con datos de ejemplo. La conexión con el servidor se activa en la próxima entrega." → "Esta versión usa datos de ejemplo; nada se guarda en el servidor." · "Próxima entrega" geliştirici dili; kullanıcıya ne olduğunu söylemiyor. tr → "Bu sürüm örnek veri kullanır; sunucuya bir şey kaydedilmez.", en → "This build uses sample data; nothing is saved to the server."

### 2. Terim tutarlılığı (aynı kavram, iki ad)

11. tr "indirilmiş maliyet" ↔ "teslim": `core.tr.arb · landedTag` "{port} teslim" → "{port} indirilmiş" (+5) · `calcTitle`/`galleryPrice` "indirilmiş maliyet", web `tr/common.ts:68` "{port} indirilmiş"; "teslim" Türkçe ticarette DAP/teslim edildi ile karışır (`orderStatus.delivered` "Teslim edildi").
12. `core.tr.arb · sortLanded · tr` · "En düşük teslim maliyeti" → "En düşük indirilmiş maliyet" · Aynı terim (+3).
13. `core.tr.arb · bdTotal · tr` · "{port} teslim toplam" → "{port} indirilmiş toplam" · Aynı terim.
14. `core.tr.arb · shareProductText · tr` · "FOB {fob} · ≈ {landed} {port} teslim" → "FOB {fob} · ≈ {landed} {port} indirilmiş" · WhatsApp metni etiketle aynı olsun.
15. es HS kodu üç adla: `core.es.arb · hsCode` "Código HS" → "Código arancelario" · web `es/market.ts:33` aynı; VE'de yerleşik ad. `core.es.arb · searchHint` "Buscar productos, proveedores o código HS" → "Buscar productos, proveedores o código SA" · `supplierSearchHint`/`supplierHsCode` ve web "código SA" diyor.
16. es yükleme limanı iki adla: `quotes.es.arb · quoteFormOrigin` ve `supplier.es.arb · supplierFobPort` "Puerto de salida" → "Puerto de embarque" · `core fobPortLabel` "Puerto de embarque" (ticari terim, +2).
17. tr aynısı: `quotes.tr.arb · quoteFormOrigin` ve `supplier.tr.arb · supplierFobPort` "Çıkış limanı" → "Yükleme limanı" · `fobPortLabel` ve web `tr/quotes.ts:40` "Yükleme limanı".
18. es değerlendirme iki adla: `core.es.arb · noRatings` "Sin evaluaciones aún" → "Sin calificaciones aún"; `supplier.es.arb · supplierReviewsTitle` "Evaluaciones" → "Calificaciones"; `supplierReviewsEmpty` "Solo los compradores con pedido entregado pueden evaluar. Aún no hay evaluaciones." → "Solo los compradores con pedido entregado pueden calificar. Aún no hay calificaciones." · Sipariş akışı (`orderFlowReview`, `orderFlowRating`) ve web "calificación" diyor.
19. tr yer ayırma iki adla: `notifications.tr.arb · notifMyCbm` "Rezervasyonunuz: {cbm}" → "Ayırdığınız: {cbm}"; `notifContainerClosingPlain` "Rezervasyon yaptığınız bir konteyner yakında kapanıyor" → "Yer ayırdığınız bir konteyner yakında kapanıyor" · `core yourReservation`, `reserveTitle` ve web "ayır" diyor.
20. `core.tr.arb · cancelReservation · tr` · "Ayırmamı iptal et" → "Ayırmayı iptal et" · İyelikli hali doğal değil.
21. `quotes.es.arb · quoteFormUseTier · es` · "Usar precio de escala {price}" → "Usar precio del tramo {price}" · Tedarikçi ekranları ve web "tramo" diyor.
22. `quotes.tr.arb · quoteFormPreset · tr` · "%30 peşin, %70 …" / "%50 peşin, %50 …" → "%30 avans, %70 …" / "%50 avans, %50 …" · Sipariş metinleri (`orderNext`, `orderFlowNextSupplier`) "avans" diyor; "%100 peşin" kalsın. Web `tr/quotes.ts:50-51` de aynı değişikliği almalı.
23. `core.en.arb · orderNext · en` (proforma_sent dalı) · "report the deposit payment" → "report the advance payment" · Tedarikçi tarafı ve ödeme şartları "advance" diyor.
24. `core.en.arb · leadTime` ve `quoteLead · en` · "Production" → "Lead time" · `supplierLeadTimeLabel`, web `en/messages.ts:60` "Lead time"; "Production 30 days" belirsiz.
25. `supplier.en.arb · supplierFactResponse · en` · "Responds in" → "Replies in" · `core respondsIn` "Replies in {time}".
26. `core.es.arb · bdCustomsFee · es` · "Tasa por Determinación del Régimen Aduanero" → "Tasa de régimen aduanero" · Web kısa etiketi (`es/market.ts:74`) aynı; uzun ad dar telefonda satırı ikiye bölüyor (−19). en: "Customs regime determination fee" → "Customs regime fee".
27. `orders.tr.arb · orderFlowRetry · tr` "Tekrar dene" ve `errors.tr.arb · errUploadFailed` "Tekrar deneyin", `notifOpenFailed` → "Yeniden dene" / "Yeniden deneyin" · `core retry`, `errUnknown` "Yeniden" diyor.
28. `supplier.es.arb · supplierColFob · es` · "FOB (MOQ → mejor)" → "FOB (mín. → mejor)" · VE alıcısı/çevirmen "MOQ" kısaltmasını arayüzün başka yerinde görmüyor ("Pedido mín."). (Web `es/supplier.ts:23` aynı.)

### 3. Dil bilgisi, doğallık

29. `quotes.tr.arb · quoteFormFill · tr` · "40HC'nin {pct}'i" → "40HC doluluk: {pct}" · `{pct}` = "%16", "%30", "%50"; ek uyumu sayıya göre değişir (%16'sı, %30'u, %50'si), sabit "'i" çoğunlukla yanlış.
30. `core.tr.arb · rfqOriginal · tr` · "{lang} yayınlandı" → "{lang} yazıldı" · "İspanyolca yayınlandı" eksik ("olarak"); kısa ve doğal.
31. `core.tr.arb · contactSupplier · tr` · "Tedarikçiyle iletişim" → "Tedarikçiye yaz" · Düğme eylem fiili ister, kısalır.
32. `core.tr.arb · conversationsEmptyBody · tr` · "Bir ürünü açıp «Tedarikçiyle iletişim»e dokunun." → "Bir ürünü açıp «Tedarikçiye yaz» düğmesine dokunun." · Tırnak sonrası ek hatalı; 31 ile uyumlu.
33. `core.es.arb · conversationsEmptyBody · es` · "Abra un producto y pulse «Contactar al proveedor»." → "Abra un producto y toque «Contactar al proveedor»." · "Pulse" İspanya kalıbı; uygulamanın geri kalanı "Toque" (`favEmptyBody`).
34. `orders.tr.arb · orderFlowMarkShipped · tr` · "Yüklendi olarak kaydet" → "Yüklemeyi kaydet" · Kısa; bir sonraki adım metni "Yüklemeyi kaydedin" diyor.
35. `orders.tr.arb · orderFlowNeedsYou · tr` · "Sizden eylem bekleyenler" → "Sizi bekleyenler" · Çeviri kokuyor ("action").
36. `supplier.tr.arb · supplierEmptyFilter · tr` · "Süzgece uyan ürün yok" → "Filtreye uyan ürün yok" · "Süzgeç" arayüzde yerleşik değil; web "filtre".
37. `notifications.tr.arb · notifQuoteReceivedTitle · tr` · "{who} yeni bir teklif gönderdi" → "{who} yeni teklif gönderdi" · `{who}` = "bir tedarikçi" olunca "bir … bir" yinelenir.
38. `core.es.arb · rfqFormTitleHint · es` · "Ej.: Spaghetti 400 g, marca propia" → "Ej.: Espagueti 400 g, marca propia" · İspanyolca yazım; web örneği de "Espagueti".
39. `core.es.arb · rfqMine · es` · "Suya" → "Mía" · Liste etiketinde "Suya" yapay; filtre zaten birinci tekil ("Mis solicitudes"). (Web "Su solicitud".)
40. `core.tr.arb · ratingLine · tr` · "… teslim edilmiş sipariş" → "… teslim edilen sipariş" · Kısa ve doğal.
41. `supplier.en.arb · supplierOverviewTitle · en` · "Your catalogue" → "Your catalog" · en geri kalanı Amerikan yazımı ("favorites"). Web en `catalogue/licence` kullanıyor — bir yazım seçilip ikisine uygulanmalı.
42. `favorites.en.arb · favAdd / favRemove / favFailed · en` · "Save to favorites" / "Remove from favorites" / "…your favorites." → "Save product" / "Remove from saved" / "Could not update saved products." · Başlık "Saved products"; iki ad.
43. `errors.en.arb · errWeakPassword · en` · "The password must have at least 6 characters." → "The password must be at least 8 characters." · Doğal kalıp (+7 ile birlikte).
44. `core.es.arb · noResultsBody · es` · "Pruebe con otro término, o publique…" → "Pruebe con otro término o publique…" · "o" öncesi virgül gereksiz.

## Kod tarafı notları (metni etkileyen)

* `features/messages/messages_screen.dart:366` — bilinmeyen sistem olayı ham kodla gösteriliyor (`return ev;`); `l.previewSystem` gibi genel bir metne düşmeli.
* `features/orders/orders_screen.dart:310`, `features/quotes/quote_form_screen.dart:659` — `'\$${f.number(…, decimals: 2)}'` `Fmt.usd`'yi atlıyor (1 $ altı 3 hane kuralı uygulanmıyor).
* `l10n/l10n.dart:30` `qtyUnit`: `qty == 1` dışında hep çoğul; es'de `1,5 cajas` doğru, tr değişmez — sorun yok.

## Web ↔ uygulama terim çelişkileri

| Kavram | Uygulama | Web | Öneri |
|---|---|---|---|
| Oturum açma (es) | "Entrar" (`authSignInTitle`, `authSignIn`) | "Ingresar" (`es/auth.ts:3,7`, `common.ts:20`) | İkisi "Ingresar" (VE'de yaygın) |
| Şifre alt sınırı | kayıt 6, değiştirme 8 | kayıt ipucu 8 | Tek değer (öneri 8) + Supabase |
| İndirilmiş maliyet (tr) | "{port} teslim", "teslim maliyeti" | "{port} indirilmiş"; ama `tr/design.ts:16` "Teslim maliyeti dökümü" | "indirilmiş" her yerde |
| HS kodu (es) | "Código HS", "Código SA", "partida" | "Código arancelario", "código SA", "Subpartida SA" | Etiket "Código arancelario", arama/sütun "código SA" |
| HS gerekçesi (tr) | "{prefix} pozisyonuna göre", "{chapter}. fasla göre" | "GTİP alt kalemi {prefix}", "GTİP faslı {ch}" | Birini seçin (öneri web'inki, kısa) |
| Yükleme limanı | es "Puerto de embarque"/"Puerto de salida"; tr "Yükleme"/"Çıkış limanı" | es "Puerto de salida (FOB)"; tr "Yükleme limanı" + "Çıkış limanı (FOB)" | es "Puerto de embarque", tr "Yükleme limanı" |
| Değerlendirme (es) | "evaluación" + "calificación" | "calificación" | "calificación" |
| Teklif durumu "sent" | "Pendiente" / "Bekliyor" (iki rol aynı) | "Esperando su respuesta" (alıcı) / "Enviada al comprador" (tedarikçi) | Uygulamaya rol bazlı iki anahtar |
| Termin (es/en) | "Producción" / "Production", tedarikçide "Plazo de producción" / "Lead time" | `messages` "Plazo"/"Lead time", `market` "Producción"/"Production" | es "Plazo de producción" (kısa: "Plazo"), en "Lead time" — iki istemcide |
| Gümrük hizmet bedeli | "Tasa por Determinación del Régimen Aduanero" | "Tasa de régimen aduanero" | Web'inki |
| Ödeme şartı (tr) | sipariş metinlerinde "avans" | hazır şartlarda "peşin" (ikisinde de) | "avans" (yalnız %100 için "peşin") |
| Kendi talebim (es) | "Suya" | "Su solicitud" | "Mía" ya da web'inki |
| E-posta etiketi (es) | "Correo" | "Correo electrónico" (kayıt) / "Correo" (hesap) | "Correo" yeterli |
| Yazım (en) | "favorites", "catalogue" | "catalogue", "licence" | Tek yazım (öneri Amerikan) |

## Terim sözlükçesi (öneri — iki istemci için bağlayıcı)

| Kavram | es (VE, usted) | tr | en |
|---|---|---|---|
| İndirilmiş maliyet | costo puesto · etiket: "puesto en {puerto}" | indirilmiş maliyet · etiket: "{liman} indirilmiş" | landed cost · "landed in {port}" |
| FOB fiyatı | precio FOB | FOB fiyatı | FOB price |
| Fiyat kademesi | tramo | kademe | tier |
| Asgari sipariş | pedido mínimo (dar: "mín.") | asgari sipariş (dar: "en az") | minimum order (dar: "min.") |
| Termin | plazo de producción (dar: plazo) | üretim süresi | lead time |
| Teklif | cotización | teklif | quote |
| Teklif talebi | solicitud (de cotización) | talep (teklif talebi) | request (for quotation) |
| Sipariş | pedido | sipariş | order |
| Proforma | proforma | proforma | proforma |
| Avans | anticipo | avans (%100: peşin) | advance |
| Ödeme dekontu | comprobante de pago | ödeme dekontu | payment receipt |
| Ödeme bildirmek | reportar pago | ödeme bildirmek | report payment |
| Ortak konteyner | contenedor compartido | ortak konteyner | shared container |
| Yer ayırmak / ayırma | reservar / reserva | yer ayırmak / ayırma | book / booking |
| Navlun / navlun payı | flete / su parte del flete | navlun / navlun payı | freight / freight share |
| Son yükleme günü | corte de carga | son yükleme | cargo cut-off |
| Yükleme limanı | puerto de embarque | yükleme limanı | port of loading |
| Varış limanı | puerto de destino | varış limanı | destination port |
| Gümrük / gümrükleme | aduana / nacionalización | gümrük / gümrükleme | customs / customs clearance |
| Gümrük vergisi | arancel | gümrük vergisi | import duty |
| KDV | IVA | KDV (IVA) | VAT (IVA) |
| GTİP / HS | código arancelario (dar: código SA), partida, capítulo | GTİP, pozisyon, fasıl | HS code, heading, chapter |
| Gümrük müşaviri | agente de aduanas | gümrük müşaviri | customs broker |
| Konşimento | BL | konşimento | B/L |
| Yükleme (sevk) | embarque | yükleme | shipment |
| Doğrulanmış | verificado | doğrulanmış | verified |
| Değerlendirme | calificación | değerlendirme | rating / review |
| Vitrin | vitrina | vitrin | storefront |
| Ticari unvan / vergi no | razón social / RIF (VE), número fiscal (VKN) | ticari unvan / vergi numarası (VKN) | legal name / tax number |
| Oturum açmak | ingresar | giriş yapmak | sign in |
| Kayıtlı ürünler | favoritos | favoriler | saved products |
