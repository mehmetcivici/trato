# Uygulama erişilebilirlik ve uyarlanırlık incelemesi

Salt-okunur kod incelemesi, 2026-12-06. Hiçbir proje dosyası değiştirilmedi; uygulama/ekran okuyucuyla çalıştırma
yapılmadı (`flutter test/run` yasak) — bulgular kod okumasından. "Doğrulanmalı" yazanlar davranış testi ister.

**Okunan:** tamamı — `ui/pressable.dart`, `ui/button.dart`, `ui/basics.dart`, `ui/field.dart`, `ui/states.dart`,
`ui/pane.dart`, `theme/tokens.dart`, `theme/theme.dart`, `ui/signature/{chat_bubble,order_timeline,container_bar,price_tag}.dart`,
`core/format.dart`, `l10n/l10n.dart`; bölüm bölüm — `app/shell.dart` (100–520), `features/messages/messages_screen.dart`
(60–660), `ui/signature/{product_card,route_strip}.dart`, `features/notifications/notifications_screen.dart`,
`features/product/product_screen.dart` (600–830), `features/quotes/quote_form_screen.dart`, `features/orders/order_actions.dart`
(680–715), `features/favorites/favorite_button.dart`, `features/auth/auth_screens.dart` (295–340), `domain/models.dart` (15–35).
Betikle taranan: `lib/` altında 83 Dart dosyası (IconButton, Pressable, Semantics, CustomPaint, sabit yükseklik, `maxLines`,
yön, renk kullanımı). Kontrast: WCAG 2.1 formülüyle betikle hesaplandı.

Olumlu: tüm ikon düğmeleri `TIconButton` (ipucu zorunlu, 13 kullanım hepsi etiketli); Material `IconButton`/`InkWell`
yok; imza bileşenlerinin dördü (fiyat etiketi, konteyner çubuğu, rota şeridi, sipariş çizelgesi) `Semantics` + `ExcludeSemantics`
ile tek cümle veriyor; bağlantı şeritleri `liveRegion`; `textScaler` kıstırması yok (sistem ölçeği tam uygulanıyor);
⌘/Ctrl+K, ⌘/Ctrl+1…n, Enter/Shift+Enter, Esc, ↑/↓ tanımlı; masaüstü en küçük pencere 900×600 (macOS/Windows) ayarlı.

---

## Engelleyici

### E1 · Zaman damgaları UTC gösteriliyor
`domain/models.dart:25` `DateTime _t(Object? v) => DateTime.parse(v as String);` — Supabase `timestamptz`'yi
`…+00:00` döndürür → `isUtc == true`. `toLocal()` yalnız 3 yerde (`company_profile_screen.dart:200`,
`my_products_screen.dart:641`, `storefront_screen.dart:175`). Etkilenen: mesaj saati (`messages_screen.dart:398`),
gün ayracı ve "Hoy/Ayer" (`messages_screen.dart:385-388`), konuşma listesi saati (`l10n/l10n.dart:54-59`), sipariş çizelgesi
(`order_timeline.dart:128,189`), bildirim zamanı, BCV kur saati (`shell.dart:476`), `Fmt.daysBetween` hesapları.
**Etki:** Caracas (UTC−4) kullanıcısı 10:00'da gelen mesajı 14:00 görür; 20:00'den sonraki mesajlar ertesi günün
ayracına düşer; "cierra hoy" günleri kayar. Fixture saatleri yerel ürettiği için (`fixture_data.dart:16-17`) testler yakalamaz.
**Düzeltme:** tek noktada yerele çevir (tarih-yalnız alanlar `2026-12-10` zaten yerel, `toLocal()` onlarda etkisiz):
```dart
// domain/models.dart:25 (aynısı domain/catalog_admin.dart:20,235, domain/notifications.dart:52-53, data/repositories.dart:123)
DateTime _t(Object? v) => DateTime.parse(v as String).toLocal();
```
Fixture'a bir `Z`'li zaman damgası ekleyen birim testi: `format_test.dart`'ta `Fmt('es').time(DateTime.parse('2026-12-05T14:05:00Z').toLocal())`.

### E2 · Miktar adımlayıcının − / + düğmeleri etiketsiz
`ui/field.dart:423-431` — `Pressable(onTap: …, builder: …)` `semanticLabel` ve `Tooltip` yok; ayrıca odak halkası yok.
Kullanım: ürün sayfası indirilmiş maliyet hesabı (`product_screen.dart:499`), konteynerde yer ayırma (`containers_screen.dart:268`).
**Etki:** TalkBack/VoiceOver "düğme" der, ne yaptığını söylemez; klavyede odak görünmez. Ürünün 1 numaralı özelliği.
**Düzeltme:** (ARB'ye `qtyLess`/`qtyMore` ekleyin: "Menos"/"Más", "Azalt"/"Artır", "Decrease"/"Increase")
```dart
Widget btn(IconData icon, int dir, String label) => Tooltip(
  message: label,
  child: Pressable(
    onTap: () => widget.onChanged(_step(dir)),
    semanticLabel: '$label · ${widget.unitLabel}',
    builder: (context, s) => FocusRing(visible: s.focused, child: Container(/* … */)),
  ),
);
```

---

## Ciddi

### C1 · `ink3` metin rengi AA altında (69 kullanım)
`theme/tokens.dart:59` `ink3 #7C8782`: paper üzerinde 3,72 · ground 3,36 · seaWash 3,15 · hover 3,48 (gerekli 4,5).
`color: c.ink3` 69 yerde, çoğu `t.small` (11 px, `wdth 84` dar) — tarih, "cierra en…", MOQ satırı, kart alt bilgisi,
sohbet saati, gün ayracı. **Etki:** düşük görüşlü kullanıcı ve güneşte telefon ekranında bu satırlar okunmaz; en küçük
yazı en düşük kontrastla birleşiyor. **Düzeltme:** metin için ayrı belirteç; `ink3` çizgi/ikon için kalsın:
```dart
ink3Text: Color(0xFF5F6A65), // paper 5,62 · ground 5,08 · seaWash 4,76
```
(Koyu tema `ink3 #7D8983` seaWash `#173A31` üzerinde 3,43 — orada da `#95A19B` gibi açık bir ton.) Web aynı paleti kullanıyor;
aynı karar web'e de uygulanmalı.

### C2 · `signal` / `ok` metni ve okunmamış rozeti AA altında
`tokens.dart:72,74` — `signal #D9432F` paper 4,38 · ground 3,96 · signalWash 3,73; `ok #1F8A4C` paper 4,38 · seaWash 3,71.
Kullanım: form hataları (`auth_screens.dart:153,276,466`, `rfqs_screen.dart:436,502`, `containers_screen.dart:298`,
`quote_card.dart:319` 12 px), `StatusLabel(tone: signal/ok, filled: true)` (`basics.dart:62-75`: signal metni
signalWash'ta 3,73, ok metni seaWash'ta 3,71), "No enviado" (`chat_bubble.dart:214`), okunmamış konuşma saati
(`messages_screen.dart:135`), kademe indirimi (`product_screen.dart:448`). `CountBadge` beyaz/`signal` 4,38, 11 px
(`basics.dart:112-115`); koyu temada beyaz/`#F0644F` **3,16**. **Düzeltme:**
```dart
signalText: Color(0xFFB83422), // paper 5,91 · signalWash 5,04; CountBadge zemini de bu (beyaz 5,91)
okText:     Color(0xFF17733F), // paper 5,90 · seaWash 5,00
// koyu tema CountBadge: metin c.onTag (#13211C) → #F0644F üzerinde 5,26
```

### C3 · Form alanlarının etiketi alana bağlı değil
`ui/field.dart:94-103` (`TField`) ve `280-288` (`TSelect`): etiket alanın üstünde ayrı `Text`; `TextField`'ın kendi
etiketi yok (yalnız `hint`). Kullanım: giriş/kayıt (8), hesap (5), sipariş akışı (6), talep formu (4), kademe editörü (4)…
**Etki:** ekran okuyucu "düzenleme alanı" der; form denetimleri arasında gezerken (rotor/Tab) hangi alanın e-posta,
hangisinin şifre olduğu söylenmez. **Düzeltme:**
```dart
if (label == null) return field;
return MergeSemantics(
  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
    Text(label!, style: context.t.label.copyWith(color: c.ink2)),
    const SizedBox(height: 6),
    field,
  ]),
);
```

### C4 · Pressable etiketi + içerdeki metin: çift okuma (doğrulanmalı)
`ui/pressable.dart:65-70` — `Semantics(label: semanticLabel)` birleştirme sınırı değil; çocuktaki `Text` aynı düğüme
eklenir → `TButton` (`button.dart:53` + `101`), `TChip` (`basics.dart:20`+`35`), `TLink`, gezinme ögeleri
"Enviar\nEnviar" okunur; kartlarda (`product_card.dart:105`) başlık 3 kez (etiket + `Image.semanticLabel` + başlık metni).
Projede `bySemanticsLabel`/`ensureSemantics` kullanan tek test yok. **Düzeltme:** basit düğmelerde çocuk semantiğini dışla,
dokunma eylemini `Semantics`'e taşı (yoksa dışlanan `GestureDetector` eylemi de gider):
```dart
// Pressable'a: final bool exclusive; (TButton, TIconButton, TChip, TLink, TSegmented, gezinme ögeleri: true)
return Semantics(
  button: widget.button, enabled: _enabled, selected: widget.selected,
  label: widget.semanticLabel,
  onTap: widget.exclusive && _enabled ? widget.onTap : null,
  excludeSemantics: widget.exclusive && widget.semanticLabel != null,
  child: FocusableActionDetector(/* … */),
);
```
Kartlarda (iç içe favori/tedarikçi bağlantısı var) `exclusive` kullanmayın; yerine `Image(excludeFromSemantics: true)`.
Doğrulama: `tester.ensureSemantics()` + `expect(tester.getSemantics(find.byType(TButton)), matchesSemantics(label: 'Enviar', isButton: true, hasTapAction: true))`.

### C5 · Okunmamış sayısı gezinmede çıplak rakam
`app/shell.dart:230,246` (alt çubuk), `294,310` (ray), `380,404-407` (yan menü; siparişte `trailing: '$activeOrders'` 466),
`messages_screen.dart:104,153` (konuşma satırı). Etiket yalnız bölüm adı; `CountBadge` metni "3" birleşir.
**Etki:** "Mensajes 3 Mensajes" — 3'ün ne olduğu belli değil; konuşma satırında okunmamış olduğu söylenmiyor.
**Düzeltme:**
```dart
semanticLabel: (badges[s] ?? 0) > 0 ? '${s.label(l)}, ${l.unreadCount(badges[s]!)}' : s.label(l),
// konuşma satırı:
semanticLabel: [conv.counterpart.name, if (conv.unread > 0) l.unreadCount(conv.unread), _preview(l, conv, context.lang)].join(', '),
```

### C6 · Sohbet: gönderen söylenmiyor, yeni mesaj duyurulmuyor, satır içi eylemler küçük
* `ui/signature/chat_bubble.dart:121-166` — kendi/karşı mesaj yalnız hizalama ve renkle ayrılıyor; semantikte kimin yazdığı yok.
  `Semantics(label: m.mine ? l.youLabel : counterpartName, child: bubble)` (ARB'ye "Usted"/"Siz"/"You" — web'de `messages.you` var).
* `features/messages/messages_screen.dart:375-412` — yeni gelen mesaj için canlı duyuru yok (projede `SemanticsService` 0).
  ```dart
  ref.listen(messagesProvider(conversation.id), (prev, next) {
    final last = next.value?.lastOrNull;
    if (last != null && !last.mine && last.id != prev?.value?.lastOrNull?.id) {
      SemanticsService.announce('${conversation.counterpart.name}: ${last.translationFor(lang) ?? last.body}', Directionality.of(context));
    }
  });
  ```
* `chat_bubble.dart:181-182` — "Ver original", "Traducir", "Reintentar" hedefleri dokunmatikte ≈26 dp, masaüstünde ≈14 dp
  (11 px metin, dikey dolgu 6/0). `ConstrainedBox(constraints: BoxConstraints(minHeight: context.isPointerPlatform ? 28 : 44))`.
* `chat_bubble.dart:161-164` — "Kopyala"/"orijinali göster" menüsü yalnız sağ tık/uzun basmada; klavye ve ekran okuyucu
  erişemez. `Semantics(customSemanticsActions: {CustomSemanticsAction(label: l.copyText): …})` + odaklanabilir balonda
  `Shift+F10`/menü tuşu. Ayrıca `SelectableText` (138) kendi uzun basma tanıyıcısını taşır; telefonda metin üstünde uzun
  basma menü yerine seçimi açabilir — doğrulanmalı.
* Menü ögeleri dokunmatikte 36 dp (`chat_bubble.dart:71,77`) → `height: context.controlHeight`.

### C7 · Hata mesajları duyurulmuyor
`auth_screens.dart:153,276,466`, `rfqs_screen.dart:436,502`, `containers_screen.dart:298`, `quote_card.dart:319`,
`company_profile_screen.dart:229`, `order_actions.dart:385,510,627,709` — düz `Text(_error!)`. **Etki:** "Correo o contraseña
incorrectos" ekranda belirir, ekran okuyucu sessiz kalır; kullanıcı düğmeye tekrar basar. **Düzeltme:** ortak bileşen:
```dart
class FormError extends StatelessWidget {
  const FormError(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(text, style: context.t.data.copyWith(color: context.c.signalText)),
  );
}
```

### C8 · Sabit yükseklikler metin ölçeği 1,3–2,0'da kırılıyor
`textScaler` kıstırması yok (doğru), ama kaplar sabit:
* `ui/pane.dart:47` başlık `height: 56`: başlık 16/22 + alt başlık 12/≈16 → 1,0'da 38, **1,5'te 57, 2,0'da 76** → RenderFlex taşması (her ekranın başlığı).
* `ui/signature/product_card.dart:129-130` başlık `SizedBox(height: 38)` + `maxLines: 2`: 2 satır 1,0'da 38 → **1,15'te bile** satıcı satırının üstüne biner (ellipsis kırpmaz).
* `ui/field.dart:155-156` arama `SizedBox(height: controlHeight)`; `ui/button.dart:76` `height: height`; `field.dart:247` `TSelect`;
  `basics.dart:24` `TChip`; `basics.dart:109` `CountBadge` 18 dp (11 px × 2,0 = 22); `shell.dart:222` alt çubuk 56; `shell.dart:384,428` yan menü 36.
**Düzeltme:** `height:` yerine alt sınır:
```dart
// pane.dart:46-47
constraints: const BoxConstraints(minHeight: 56),
padding: EdgeInsets.only(left: onBack != null ? 4 : 16, right: 8, top: 6, bottom: 6),
// product_card.dart:129
SizedBox(height: MediaQuery.textScalerOf(context).scale(13.5) * (19 / 13.5) * 2, child: …)
// button.dart:76, field.dart:155/247, basics.dart:24
constraints: BoxConstraints(minHeight: height),
```
Golden'a 1,3 ve 2,0 ölçekli birer telefon görüntüsü eklenmesi önerilir (`MediaQuery(data: …copyWith(textScaler: TextScaler.linear(2)))`).

### C9 · 48 dp (ve 44 dp) altı dokunma hedefleri
BRIEF ≥44 dp diyor; Android yönergesi 48. 44'ün de altında kalanlar:
| Yer | Boyut (dokunmatik) |
|---|---|
| `product_screen.dart:793-795` görsel seçici | 28×28 |
| `field.dart:144-146` aramayı temizle | 32×32 |
| `product_screen.dart:817-829` fotoğraf künyesi bağlantısı | ≈14 yükseklik |
| `chat_bubble.dart:181-182` satır içi eylem | ≈26 |
| `basics.dart:24` `TChip` (filtre çipleri) | 36 |
| `quote_form_screen.dart:710` kalemi kaldır (`_wRemove = 36`, `TIconButton` 44'ü 36'ya sıkışır) | 36 |
| `chat_bubble.dart:71,77` bağlam menüsü ögeleri | 36 |
| `field.dart:323` `TSegmented` | 42 |
Düzeltme: görsel yüzey küçük kalabilir, vuruş alanı büyür — `SizedBox(width: 44, height: 44, child: Center(child: görsel))`
ya da `Padding` ile; `_wRemove = 44`.

### C10 · Bildirimde "okunmamış" = "seçili"
`features/notifications/notifications_screen.dart:236-240` `Pressable(selected: unread, semanticLabel: title + body)`.
**Etki:** ekran okuyucu okunmamış her bildirimi "seçili" diye okur; okunmamış olduğu söylenmez.
**Düzeltme:** `selected` kaldır; `semanticLabel: [if (unread) l.unreadCount(1) /* ya da yeni 'Sin leer' */, text.title, ?text.body, when].join('. ')`.

### C11 · Mesajlar üç bölmede orta sütun ≈186 dp
`messages_screen.dart:44` ana 340 + `:337` bağlam 340 + `shell.dart:456` yan menü 232 → 1100 dp pencerede sohbet
1100−232−340−340−2 ≈ **186 dp**; balon `clamp(240, 560)` (480) ondan geniş, yazma alanı ipucu tek satırda kırpılır.
Teklif yazarken (`quote_form_screen.dart:40` form 640) sohbet ≈228 dp. **Düzeltme:** bağlam bölmesini genişliğe göre aç:
```dart
final showSide = size.isExpanded && _contextOpen && !widget.embedded && MediaQuery.sizeOf(context).width >= 1360;
```

### C12 · Odak görünmeyen 20 tıklanabilir öge
Builder'ında `focused` hiç kullanılmayan `Pressable`'lar: `field.dart:138,423`, `rfq_row.dart:46`, `chat_bubble.dart:178`,
`shell.dart:227,481`, `messages_screen.dart:101,512,729,759,928`, `rfq_message_card.dart:27`, `product_screen.dart:790,817`,
`my_products_screen.dart:435,555`, `market_screen.dart:395`, `order_actions.dart:693`, `orders_screen.dart:118,406`.
**Etki:** masaüstünde Tab ile konuşma/sipariş/talep listesinde, yıldız puanında, yan menü hesap satırında nerede olunduğu görünmez.
**Düzeltme:** builder'ı `FocusRing(visible: s.focused, child: …)` ile sarın (liste satırlarında halka yerine
`border: Border(left: BorderSide(color: s.focused ? c.sea : …, width: 2))` de olur).

### C13 · `_LinkTap` klavye ve ekran okuyucuya kapalı
`features/product/product_screen.dart:611-620` `MouseRegion` + `GestureDetector`; kullanım `:561` ("Cabe en TR-MRS-…" konteyner
satırı). Odak almaz, düğme olarak duyurulmaz. **Düzeltme:** `Pressable(onTap: onTap, semanticLabel: …, builder: (c, s) => FocusRing(visible: s.focused, child: child))`.

### C14 · Boş puan yıldızları görünmez
`features/orders/order_actions.dart:700` seçilmemiş yıldız `c.line #D9DDD7` paper'da **1,37:1** (grafik öge için gerekli 3:1).
**Düzeltme:** `color: i <= _rating ? c.tagDeep : c.ink3` (3,72) ya da çizgi yıldız ikonu `ink2`.

---

## Orta

* **Başlık semantiği yok** (projede `header: true` 0): `ui/pane.dart:63-68` ekran başlığı, `ui/basics.dart:164-180` bölüm başlığı.
  `Semantics(header: true, child: Text(title, …))` — ekran okuyucuda başlıklar arası atlama çalışır.
* **Sipariş çizelgesi** `order_timeline.dart:40-41`: anlam etiketi yalnız "PED-0012: Embarcado"; kaçıncı adım, tarih ve not
  yok. `'${order.number}: ${status}, ${l.stepOf(last+1, stops.length)}, ${f.date(reachedAt)}'`. Şimdiki durak halkası
  `tag` (paper'da 1,44:1, `:67`) — kalın yazı ayırıyor ama halkanın dışına 1 px `tagDeep` çizgi eklenmeli.
* **Konteyner çubuğunda kendi payı** yalnız sarı renkle: `container_bar.dart:209` etiket `'${k.code}: $used'`;
  `if (k.myReservedCbm > 0) ', ${l.yourReservation(f.cbm(k.myReservedCbm))}'` ekleyin. Aynı dosya `:251-256`:
  `usedText` ve `freeText` esnek değil → 320 dp + ölçek 1,5'te satır taşar; `Wrap` kullanın.
* **Ana/detayda Esc sonrası odak kaybı** `ui/pane.dart:109-111`: detay kapanınca odak kök `Focus`'a (`shell.dart:196`) düşer,
  seçili satıra dönmez. Satır `FocusNode`'unu sakla, `onEscape` sonunda `rowFocus.requestFocus()`. Ayrıca
  `messages_screen.dart:327-328` sohbet açılınca odak yazma alanına değil bölmeye gidiyor; masaüstünde
  `_Composer`'a `autofocus: context.isPointerPlatform` verin (Enter ile hemen yazılır).
* **Sağ tık / uzun basma eylemleri** `ui/pressable.dart:100-102` yalnız işaretçiyle; klavyede `Shift+F10`/menü tuşu,
  semantikte `customSemanticsActions` yok (ürün durumu menüsü `my_products_screen.dart:385`, sohbet balonu).
* **Rol seçimi ve bölümlü seçici radyo değil** `auth_screens.dart:305-309`, `field.dart:316-320`: `selected` veriliyor ama
  `inMutuallyExclusiveGroup: true` + `checked: selected` yok → "seçili düğme" diye okunur, grup olduğu anlaşılmaz.
* **Görsel seçici seçili durumu** `product_screen.dart:790-792` `selected: i == _index` verilmiyor.
* **Kart içinde görsel etiketi** `product_card.dart:60` `semanticLabel: title` — kart zaten başlıkla etiketli; kart içinde
  `excludeFromSemantics: true`. Ürün sayfasındaki büyük görselde kalsın.
* **Fiyat etiketi yığık kipte tutar kırpılır** `price_tag.dart:50` `Text('≈ $amount', maxLines: 1)` `overflow` yok → dar kart
  + ölçek 1,3'te rakam sessizce kesilir (fiyat!). `FittedBox(fit: BoxFit.scaleDown, child: …)`.
* **Sabit genişlikler**: teklif kalem satırı 476 dp sabit sütun (`quote_form_screen.dart:551`), ürün tablosu sütunları
  (`my_products_screen.dart:525-528`), bildirim paneli 400 (`notifications_screen.dart:82`). Masaüstü en küçük pencere 900
  olduğundan taşma yok; metin ölçeğinde sayılar kırpılır — sütunlarda `TextOverflow.ellipsis` + `Tooltip`.
* **Yazma alanında Enter** `messages_screen.dart:578-585`: IME birleştirmesi sırasında Enter da gönderir;
  `if (_ctl.value.composing.isValid) return KeyEventResult.ignored;` ekleyin (macOS basılı tut aksan menüsü).

## Cila

* **Simgeli anlam etiketleri**: `price_tag.dart:66` "≈ $4,82 …" ve `route_strip.dart:37` "→" — TalkBack "yaklaşık eşittir",
  "sağ ok" okur. Etikette `l.estimated` zaten var; "≈" yerine sözcük, "→" yerine ", " ya da ARB'de "{a} a {b}".
* **Yön**: `EdgeInsets.only(left/right)` 25, `fromLTRB` 64, `Alignment.centerLeft/Right` 36, `TextAlign.left/right` 21;
  yönlü karşılık yalnız 2. RTL hedef değil; yeni ortak bileşenlerde `EdgeInsetsDirectional`/`AlignmentDirectional`/
  `TextAlign.start|end` kullanılsın (özellikle `ui/` altında), mevcutlar dokunulmadan kalabilir.
* **Para biçimi tutarlılığı**: `orders_screen.dart:310` ve `quote_form_screen.dart:659` `'\$${f.number(…, decimals: 2)}'`
  `Fmt.usd`'yi atlıyor; `Fmt` sabit ayırıcıları bilinçli (`format.dart:5-8` CLDR es gruplamaması) — doğru.
* **Saat biçimi**: `format.dart:76` `HH:mm` her dilde; en için kabul edilebilir (ticari), not olarak.
* **Kaydırma çubuğu**: tema tanımlı (`theme.dart:126-130`); masaüstünde varsayılan davranış gösterir, açıkça `Scrollbar` 1 yerde.
  Uzun ana listelerde (`ListView` konuşma/sipariş) `Scrollbar(thumbVisibility: context.isPointerPlatform)` düşünülebilir.

## Kontrast tablosu (açık tema, WCAG 2.1; normal metin ≥4,5, büyük/grafik ≥3)

| Ön / zemin | Oran | Durum | Kullanım |
|---|---|---|---|
| ink3 / paper | 3,72 | AA altı | 69 metin |
| ink3 / ground | 3,36 | AA altı | liste, boş durum |
| ink3 / seaWash | 3,15 | AA altı | kendi mesaj balonu saati |
| signal / paper | 4,38 | AA altı | hata metni, "No enviado" |
| signal / ground | 3,96 | AA altı | — |
| signal / signalWash | 3,73 | AA altı | StatusLabel signal (dolu) |
| ok / paper | 4,38 | AA altı | kademe indirimi |
| ok / seaWash | 3,71 | AA altı | StatusLabel ok (dolu) |
| beyaz / signal | 4,38 | AA altı | CountBadge (11 px) |
| beyaz / tag (sarı üzerine beyaz) | 1,44 | çok düşük | kullanılmıyor — `onTag` ink (11,52) doğru |
| ink / sea | 2,11 | çok düşük | kullanılmıyor — `onSea` beyaz (7,90) doğru |
| tag halka / paper | 1,44 | grafik <3 | çizelge şimdiki durak |
| line yıldız / paper | 1,37 | grafik <3 | boş puan yıldızı |
| tagDeep / tag | 4,38 | AA altı | (kullanım bulunmadı; tag %25 zeminde 5,74 geçer) |
| koyu: beyaz / signal #F0644F | 3,16 | AA altı | CountBadge |
| koyu: ink3 / seaWash | 3,43 | AA altı | kendi mesaj balonu saati |
| Geçenler | | | ink/paper 16,6 · ink2/paper 7,5 · ink2/ground 6,8 · sea/paper 7,9 · onSea/sea 7,9 · onTag/tag 11,5 · tagDeep/paper 6,3 · seaText(koyu)/paper 8,4 |
