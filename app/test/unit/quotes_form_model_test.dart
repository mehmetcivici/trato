import 'package:flutter_test/flutter_test.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/features/quotes/quote_form_model.dart';

QuotableProduct _termo() => QuotableProduct.fromJson({
  'id': 'p1',
  'slug': 'termo',
  'title': {'es': 'Termo 1 L', 'tr': 'Termos 1 L'},
  'unit': 'pcs',
  'moq': 500,
  'fob_port': 'TRMER',
  'lead_time_days': 25,
  'units_per_carton': 24,
  'carton_cbm': 0.085,
  'price_tiers': [
    {'min_qty': 3000, 'unit_price_usd': 3.60},
    {'min_qty': 500, 'unit_price_usd': 4.10},
    {'min_qty': 1000, 'unit_price_usd': 3.85},
  ],
});

const _presets = {PaymentPreset.adv30bl70: '30 % de anticipo, 70 % contra copia del BL'};

QuoteFormModel _model() =>
    QuoteFormModel(lang: 'es', today: DateTime(2026, 12, 5), originPort: 'TRMER', products: [_termo()]);

void main() {
  test('parseNum: es/tr binlik ve ondalık, en', () {
    expect(parseNum('1.200', 'es'), 1200);
    expect(parseNum('3,85', 'es'), 3.85);
    expect(parseNum('1.234,5', 'tr'), 1234.5);
    // Ortak kural: es/tr'de nokta yalnız geçerli binlik gruplaması; aksi belirsiz → null (hata).
    expect(parseNum('0.58', 'es'), isNull);
    expect(parseNum('0,58', 'es'), 0.58);
    expect(parseNum('1,234.5', 'en'), 1234.5);
    expect(parseNum('', 'es'), isNull);
    expect(parseNum('abc', 'es'), isNull);
  });

  test('Y2: es\'te "0.580" birim fiyatı 580 sayılmaz, satır hatası verir', () {
    expect(parseNum('0.580', 'es'), isNull);
    expect(parseNum('0.580', 'tr'), isNull);
    expect(parseNum('0.580', 'en'), 0.58);
    final m = _model();
    final l = m.lines.first;
    m.setQty(l, '1.200');
    l.description = 'Termo';
    l.price = '0.580';
    expect(m.lineIssues(l).price, isTrue);
    l.price = '0,580';
    expect(m.lineIssues(l).price, isFalse);
  });

  test('send_quote: FOB/EXW\'de navlun gönderilmez (arka uç freight_usd > 0 → invalid_input)', () {
    for (final inc in [Incoterm.fob, Incoterm.exw]) {
      final m = _model();
      m.incoterm = Incoterm.cfr;
      m.freight = '500';
      m.incoterm = inc;
      final l = m.lines.first;
      l.description = 'Termo';
      m.setQty(l, '1.200');
      l.price = '3,85';
      expect(m.freightUsd, 0);
      expect(m.toDraft(_presets).quoteJson()['freight_usd'], 0, reason: inc.wire);
    }
  });

  test('termin günü ortak ayrıştırıcıyla: tam gün olmalı', () {
    final m = _model();
    m.lead = '3,5';
    expect(m.issues(_presets), contains(QuoteFormIssue.lead));
    m.lead = '30';
    expect(m.issues(_presets), isNot(contains(QuoteFormIssue.lead)));
  });

  test('kademe fiyatı: miktara göre seçilir, MOQ altında ilk kademe', () {
    final p = _termo();
    expect(p.priceFor(400), 4.10);
    expect(p.priceFor(500), 4.10);
    expect(p.priceFor(999), 4.10);
    expect(p.priceFor(1000), 3.85);
    expect(p.priceFor(5000), 3.60);
    expect(p.cbmFor(1200), closeTo(4.25, 1e-9)); // 50 koli × 0,085
    expect(p.cbmFor(1201), closeTo(4.335, 1e-9)); // 51 koli
  });

  test('ürün seçimi: açıklama (es), MOQ, kademe fiyatı, m³, termin; miktar değişince fiyat güncellenir', () {
    final m = _model();
    final l = m.addProductLine(_termo());
    expect(m.lines, hasLength(1), reason: 'boş ilk satır kullanılır');
    expect(l.description, 'Termo 1 L');
    expect(l.qty, '500');
    expect(l.price, '4,1');
    expect(m.lead, '25');
    m.setQty(l, '1.200');
    expect(l.price, '3,85');
    expect(l.cbm, '4,25');
    expect(m.belowMoq(l), isFalse);
    m.setQty(l, '300');
    expect(m.belowMoq(l), isTrue);
  });

  test('elle fiyat korunur; "kademe fiyatını kullan" geri alır', () {
    final m = _model();
    final l = m.addProductLine(_termo());
    m.setPrice(l, '3,70');
    m.setQty(l, '3000');
    expect(l.price, '3,70', reason: 'elle girilen fiyat üzerine yazılmaz');
    expect(m.listPrice(l), 3.60);
    m.useTierPrice(l);
    expect(l.price, '3,6');
  });

  test('canlı toplam: Σ round(adet×fiyat,2) + CFR navlunu; m³ ve 40HC yüzdesi', () {
    final m = _model();
    final a = m.addProductLine(_termo());
    m.setQty(a, '1.200'); // 1.200 × 3,85 = 4.620
    final b = m.addFreeLine()
      ..description = 'Caja exhibidora'
      ..qty = '100'
      ..price = '1,6'
      ..cbm = '1,5';
    expect(m.lineAmount(b), 160);
    expect(m.totalUsd, 4780);
    m.incoterm = Incoterm.cfr;
    m.freight = '500';
    expect(m.totalUsd, 5280);
    expect(m.totalCbm, closeTo(5.75, 1e-9));
    expect(m.pctOf40hc, closeTo(5.75 / 68 * 100, 1e-9));
    m.incoterm = Incoterm.fob;
    expect(m.totalUsd, 4780, reason: 'FOB/EXW navlun içermez');
  });

  test('doğrulama: boş form, hatalı satır sırası, CFR navlunu, geçmiş geçerlilik, ödeme metni', () {
    final m = _model();
    expect(m.issues(_presets), contains(QuoteFormIssue.noItems));
    final l = m.addFreeLine();
    l.description = 'Línea';
    l.qty = '10';
    m.lines.first.description = 'Primera';
    m.lines.first.qty = '5';
    m.lines.first.price = '2';
    expect(m.issues(_presets), {QuoteFormIssue.items});
    expect(m.firstBadLine, 2);
    l.price = '0';
    expect(m.issues(_presets), isEmpty, reason: 'fiyat 0 geçerli (numune)');
    m.incoterm = Incoterm.cif;
    expect(m.issues(_presets), {QuoteFormIssue.freight, QuoteFormIssue.dest});
    m.freight = '350';
    m.destPort = 'VELAG';
    m.validUntil = DateTime(2026, 12, 4);
    expect(m.issues(_presets), {QuoteFormIssue.valid});
    m.validUntil = DateTime(2026, 12, 19);
    m.preset = PaymentPreset.other;
    expect(m.issues(_presets), {QuoteFormIssue.payment});
    m.paymentOther = 'Contado';
    expect(m.issues(_presets), isEmpty);
  });

  test('taslak: send_quote biçimi; ürün satırında boş m³ → null (sunucu hesaplar), serbestte 0', () {
    final m = _model();
    final a = m.addProductLine(_termo());
    m.setCbm(a, '');
    expect(a.cbm, '1,785', reason: 'boşaltınca otomatik m³ geri gelir (500 → 21 koli)');
    a.cbm = '';
    final b = m.addFreeLine()
      ..description = 'Flete interno'
      ..qty = '1'
      ..price = '120';
    final d = m.toDraft(_presets);
    expect(d.items, hasLength(2));
    expect(d.items[0].productId, 'p1');
    expect(d.items[0].cbm, isNull);
    expect(d.items[1].cbm, 0);
    expect(d.paymentTerms, _presets[PaymentPreset.adv30bl70]);
    final j = d.quoteJson();
    expect(j['valid_until'], '2026-12-19');
    expect(j['incoterm'], 'FOB');
    expect(j['freight_usd'], 0);
    expect(d.totalUsd, 2050 + 120);
    expect(b.key, isNot(a.key));
  });

  test('talepten açılış: ilk satır talep başlığı ve miktarı, varış limanı talepten', () {
    final r = RfqItem.fromJson({
      'id': 'r-1',
      'title': 'Termo 1 L marca propia',
      'details': '',
      'lang': 'es',
      'qty': 1200,
      'unit': 'pcs',
      'dest_port': 'VEPBL',
      'status': 'open',
      'quote_count': 0,
      'created_at': '2026-12-01T10:00:00',
      'expires_at': '2026-12-31T10:00:00',
    });
    final m = QuoteFormModel(lang: 'es', today: DateTime(2026, 12, 5), originPort: 'TRMER', rfq: r);
    expect(m.rfqId, 'r-1');
    expect(m.destPort, 'VEPBL');
    expect(m.lines.single.description, 'Termo 1 L marca propia');
    expect(m.lines.single.qty, '1200');
  });
}
