import 'package:flutter/foundation.dart';

import '../../core/numbers.dart';
import '../../domain/models.dart';

/// Girdi kutusundaki sayıyı dile göre okur — ortak kural `core/numbers.dart`
/// (es/tr `1.000,5`, en `1,000.5`). Boş, geçersiz ya da belirsiz (es'te `0.580`,
/// en'de `0,4`) → null; form bunu satır hatası olarak gösterir.
double? parseNum(String raw, String lang) => tryParseDecimal(raw, lang);

/// Sayıyı girdi kutusu için yazar (gruplama yok, dilin ondalık ayıracı).
String toInput(double v, String lang, {int maxDecimals = 4}) {
  final p = _pow10(maxDecimals);
  var s = ((v * p).round() / p).toString();
  if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
  return lang == 'en' ? s : s.replaceAll('.', ',');
}

double _pow10(int n) {
  var p = 1.0;
  for (var i = 0; i < n; i++) {
    p *= 10;
  }
  return p;
}

double round2(double v) => (v * 100).round() / 100;
double round3(double v) => (v * 1000).round() / 1000;

/// Hazır ödeme şartları (web `PAYMENT_PRESETS` ile aynı anahtarlar). Metin
/// teklife alıcının dilinde (es) yazılır.
enum PaymentPreset { adv30bl70, adv50, adv100, lc, cad, other }

/// Teklif formunda bir kalem satırı. Metin alanları ham girdi tutar; sayılar
/// [QuoteFormModel] içinde okunur.
class QuoteLine {
  QuoteLine({
    required this.key,
    this.productId,
    this.description = '',
    this.qty = '',
    this.unit = 'pcs',
    this.price = '',
    this.cbm = '',
    this.priceManual = false,
    this.cbmManual = false,
  });

  final int key;
  String? productId;
  String description;
  String qty;
  String unit;
  String price;
  String cbm;

  /// Kullanıcı fiyatı elle değiştirdiyse kademe fiyatı artık yazılmaz.
  bool priceManual;
  bool cbmManual;
}

/// Kalem doğrulama sonucu: hangi alan hatalı.
@immutable
class LineIssues {
  const LineIssues({this.description = false, this.qty = false, this.price = false, this.cbm = false});
  final bool description;
  final bool qty;
  final bool price;
  final bool cbm;
  bool get any => description || qty || price || cbm;
}

/// Form düzeyi hata anahtarları (arayüz ARB'den çevirir).
enum QuoteFormIssue { noItems, items, freight, dest, valid, lead, payment }

/// Teklif formunun durumu ve hesabı. Arayüzden bağımsız (birim testli):
/// kademe fiyatı seçimi, m³, canlı toplam, 40HC doluluğu, doğrulama ve
/// `send_quote` taslağı.
class QuoteFormModel extends ChangeNotifier {
  QuoteFormModel({
    required this.lang,
    required DateTime today,
    required this.originPort,
    this.destPort,
    List<QuotableProduct> products = const [],
    this.usableCbm = 68,
    RfqItem? rfq,
  }) : today = DateTime(today.year, today.month, today.day),
       validUntil = DateTime(today.year, today.month, today.day + 14) {
    setProducts(products);
    this.rfq = rfq;
    if (rfq != null) {
      rfqId = rfq.id;
      destPort = rfq.destPort;
      lines.add(
        QuoteLine(
          key: _nextKey++,
          description: rfq.title,
          qty: toInput(rfq.qty, lang),
          unit: rfq.unit,
          priceManual: true,
          cbmManual: true,
        ),
      );
    } else {
      lines.add(QuoteLine(key: _nextKey++));
    }
  }

  final String lang;
  final DateTime today;
  final double usableCbm;

  final List<QuoteLine> lines = [];
  Map<String, QuotableProduct> _byId = const {};
  List<QuotableProduct> products = const [];
  int _nextKey = 1;

  /// Bağlanan talep (form talepten açıldıysa).
  RfqItem? rfq;
  String? rfqId;

  Incoterm incoterm = Incoterm.fob;
  String originPort;
  String? destPort;
  String freight = '';
  String lead = '30';
  bool leadManual = false;
  DateTime validUntil;
  PaymentPreset preset = PaymentPreset.adv30bl70;
  String paymentOther = '';
  String notes = '';

  /// Gönder denendikten sonra hatalar gösterilir.
  bool showErrors = false;

  void setProducts(List<QuotableProduct> list) {
    products = list;
    _byId = {for (final p in list) p.id: p};
  }

  QuotableProduct? productOf(QuoteLine l) => l.productId == null ? null : _byId[l.productId];

  bool get includesFreight => incoterm == Incoterm.cfr || incoterm == Incoterm.cif;

  void changed() => notifyListeners();

  // ── kalemler ──

  QuoteLine addFreeLine() {
    final l = QuoteLine(key: _nextKey++);
    lines.add(l);
    notifyListeners();
    return l;
  }

  /// Ürünle yeni kalem: açıklama, birim, MOQ miktarı, kademe fiyatı, m³.
  QuoteLine addProductLine(QuotableProduct p, {String? description}) {
    // Boş tek satır varsa onu kullan (ilk açılış).
    final blank = lines.length == 1 && _isBlank(lines.first) ? lines.first : null;
    final l = blank ?? QuoteLine(key: _nextKey++);
    _applyProduct(l, p, description: description);
    if (blank == null) lines.add(l);
    _syncLead();
    notifyListeners();
    return l;
  }

  void setLineProduct(QuoteLine l, QuotableProduct? p, {String? description}) {
    if (p == null) {
      l.productId = null;
      l.priceManual = true;
      l.cbmManual = true;
    } else {
      _applyProduct(l, p, description: description);
    }
    _syncLead();
    notifyListeners();
  }

  bool _isBlank(QuoteLine l) =>
      l.productId == null && l.description.trim().isEmpty && l.qty.trim().isEmpty && l.price.trim().isEmpty;

  void _applyProduct(QuoteLine l, QuotableProduct p, {String? description}) {
    l.productId = p.id;
    l.description = description ?? p.title.resolve('es');
    l.unit = p.unit;
    if ((parseNum(l.qty, lang) ?? 0) <= 0) l.qty = toInput(p.moq, lang);
    l.priceManual = false;
    l.cbmManual = false;
    _autofill(l);
  }

  void removeLine(QuoteLine l) {
    lines.remove(l);
    if (lines.isEmpty) lines.add(QuoteLine(key: _nextKey++));
    _syncLead();
    notifyListeners();
  }

  void setQty(QuoteLine l, String v) {
    l.qty = v;
    _autofill(l);
    notifyListeners();
  }

  void setPrice(QuoteLine l, String v) {
    l.price = v;
    l.priceManual = true;
    notifyListeners();
  }

  void setCbm(QuoteLine l, String v) {
    l.cbm = v;
    l.cbmManual = v.trim().isNotEmpty;
    if (!l.cbmManual) _autofill(l);
    notifyListeners();
  }

  /// Kademe fiyatını yeniden uygular (kullanıcı elle değiştirdiyse geri alır).
  void useTierPrice(QuoteLine l) {
    l.priceManual = false;
    _autofill(l);
    notifyListeners();
  }

  /// Ürünlü satırda miktara göre kademe fiyatı ve m³ (elle değiştirilmediyse).
  void _autofill(QuoteLine l) {
    final p = productOf(l);
    if (p == null) return;
    final q = parseNum(l.qty, lang) ?? 0;
    final basis = q > 0 ? q : p.moq;
    if (!l.priceManual) {
      final price = p.priceFor(basis);
      l.price = price == null ? '' : toInput(price, lang);
    }
    if (!l.cbmManual) {
      final c = p.cbmFor(basis);
      l.cbm = c == null ? '' : toInput(c, lang, maxDecimals: 3);
    }
  }

  /// Termin: seçili ürünlerin en uzun termini (elle girilmediyse).
  void _syncLead() {
    if (leadManual) return;
    final days = [for (final l in lines) productOf(l)?.leadTimeDays ?? 0].where((d) => d > 0);
    if (days.isNotEmpty) lead = '${days.reduce((a, b) => a > b ? a : b)}';
  }

  void setLead(String v) {
    lead = v;
    leadManual = true;
    notifyListeners();
  }

  /// Ürünün kademe fiyatı (bilgi satırı için; MOQ altında ilk kademe).
  double? listPrice(QuoteLine l) {
    final p = productOf(l);
    if (p == null) return null;
    final q = parseNum(l.qty, lang) ?? 0;
    return p.priceFor(q > 0 ? q : p.moq);
  }

  bool belowMoq(QuoteLine l) {
    final p = productOf(l);
    final q = parseNum(l.qty, lang) ?? 0;
    return p != null && q > 0 && q < p.moq;
  }

  // ── hesap ──

  double lineAmount(QuoteLine l) {
    final q = parseNum(l.qty, lang) ?? 0;
    final p = parseNum(l.price, lang) ?? 0;
    return q > 0 && p >= 0 ? round2(q * p) : 0;
  }

  double get goodsUsd => round2(lines.fold(0.0, (s, l) => s + lineAmount(l)));

  double get freightUsd => includesFreight ? (parseNum(freight, lang) ?? 0) : 0;

  double get totalUsd => round2(goodsUsd + freightUsd);

  double get totalCbm => round3(
    lines.fold(0.0, (s, l) {
      final c = parseNum(l.cbm, lang);
      return s + (c != null && c > 0 ? c : 0);
    }),
  );

  /// 40HC'nin yüzde kaçı (68 m³ kullanılabilir hacim).
  double get pctOf40hc => usableCbm <= 0 ? 0 : totalCbm / usableCbm * 100;

  /// Ödeme şartı metni: hazır seçenek (alıcının dilinde) ya da serbest.
  String paymentText(Map<PaymentPreset, String> presetTexts) =>
      preset == PaymentPreset.other ? paymentOther.trim() : (presetTexts[preset] ?? '');

  // ── doğrulama ──

  LineIssues lineIssues(QuoteLine l) {
    final q = parseNum(l.qty, lang);
    final p = parseNum(l.price, lang);
    final c = l.cbm.trim().isEmpty ? 0.0 : parseNum(l.cbm, lang);
    return LineIssues(
      description: l.description.trim().isEmpty,
      qty: q == null || q <= 0,
      price: p == null || p < 0,
      cbm: c == null || c < 0,
    );
  }

  /// Boş bırakılmış (hiç dokunulmamış) satırlar gönderilmez.
  List<QuoteLine> get _filled => [
    for (final l in lines)
      if (!_isBlank(l)) l,
  ];

  /// Hatalar; boşsa gönderilebilir. [presetTexts] ödeme metni için.
  Set<QuoteFormIssue> issues(Map<PaymentPreset, String> presetTexts) {
    final out = <QuoteFormIssue>{};
    final filled = _filled;
    if (filled.isEmpty) out.add(QuoteFormIssue.noItems);
    if (filled.any((l) => lineIssues(l).any)) out.add(QuoteFormIssue.items);
    if (includesFreight && !(freightUsd > 0)) out.add(QuoteFormIssue.freight);
    if (includesFreight && (destPort == null || destPort!.isEmpty)) out.add(QuoteFormIssue.dest);
    if (validUntil.isBefore(today)) out.add(QuoteFormIssue.valid);
    final ld = parseNum(lead, lang);
    if (ld == null || ld < 0 || ld != ld.roundToDouble()) out.add(QuoteFormIssue.lead);
    if (paymentText(presetTexts).isEmpty) out.add(QuoteFormIssue.payment);
    return out;
  }

  /// İlk hatalı satırın sırası (1'den), yoksa null.
  int? get firstBadLine {
    final filled = _filled;
    for (var i = 0; i < filled.length; i++) {
      if (lineIssues(filled[i]).any) return i + 1;
    }
    return null;
  }

  /// `send_quote` taslağı (önce [issues] boş olmalı).
  QuoteDraft toDraft(Map<PaymentPreset, String> presetTexts) => QuoteDraft(
    incoterm: incoterm,
    originPort: originPort,
    destPort: destPort,
    leadTimeDays: parseNum(lead, lang)!.round(),
    validUntil: validUntil,
    paymentTerms: paymentText(presetTexts),
    notes: notes.trim(),
    freightUsd: freightUsd,
    rfqId: rfqId,
    items: [
      for (final l in _filled)
        QuoteDraftItem(
          productId: l.productId,
          description: l.description.trim(),
          qty: parseNum(l.qty, lang)!,
          unit: l.unit,
          unitPriceUsd: parseNum(l.price, lang)!,
          cbm: l.cbm.trim().isEmpty ? (l.productId == null ? 0 : null) : parseNum(l.cbm, lang),
        ),
    ],
  );
}
