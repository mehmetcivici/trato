import 'package:flutter_test/flutter_test.dart';
import 'package:trato/features/supplier/product_rules.dart';

void main() {
  group('parseDecimal', () {
    test('es/tr: binlik nokta, ondalık virgül', () {
      expect(parseDecimal('1.234,56', 'es'), 1234.56);
      expect(parseDecimal('1.000', 'tr'), 1000);
      // Ortak kural (core/numbers.dart): es'te nokta yalnız binlik; '4.82' belirsiz → hata.
      expect(parseDecimal('4.82', 'es')!.isNaN, isTrue);
      expect(parseDecimal('0,045', 'es'), 0.045);
      expect(parseDecimal('\$ 3,60', 'es'), 3.6);
      expect(parseDecimal('', 'es'), isNull);
      expect(parseDecimal('abc', 'es')!.isNaN, isTrue);
    });
    test('en: virgül binlik', () {
      expect(parseDecimal('1,234.5', 'en'), 1234.5);
      expect(parseDecimal('1,000', 'en'), 1000);
    });
    test('formatInput geri okunur', () {
      expect(formatInput(3.85, 'es'), '3,85');
      expect(formatInput(1000, 'es'), '1000');
      expect(parseDecimal(formatInput(0.0425, 'tr'), 'tr'), 0.0425);
      expect(formatInput(2.5, 'en'), '2.5');
    });
  });

  group('kademe doğrulaması', () {
    test('artan miktar, azalan fiyat, ilk kademe = MOQ → temiz', () {
      const tiers = [TierRow('500', '4,10'), TierRow('1.000', '3,85'), TierRow('3.000', '3,60')];
      expect(checkTiers(tiers, 500, 'es'), isEmpty);
      expect(validateTerms(moq: '500', leadTime: '25', tiers: tiers, lang: 'es').ok, isTrue);
    });
    test('ilk kademe MOQ değilse first_moq', () {
      final r = checkTiers(const [TierRow('400', '4,10'), TierRow('1000', '3,80')], 500, 'es');
      expect(r[0], contains(TierIssue.firstMoq));
      expect(r.containsKey(1), isFalse);
    });
    test('miktar artmıyorsa order_qty, fiyat düşmüyorsa order_price', () {
      final r = checkTiers(const [TierRow('500', '4,10'), TierRow('500', '3,90'), TierRow('2000', '3,95')], 500, 'es');
      expect(r[1], [TierIssue.orderQty]);
      expect(r[2], [TierIssue.orderPrice]);
    });
    test('geçersiz sayı ve sıfır; boş satır atlanır', () {
      final r = checkTiers(const [TierRow('500', '0'), TierRow('', ''), TierRow('x', '3')], 500, 'es');
      expect(r[0], [TierIssue.price]);
      expect(r.containsKey(1), isFalse);
      expect(r[2], contains(TierIssue.qty));
    });
    test('MOQ, termin ve en az bir kademe', () {
      final v = validateTerms(moq: '0', leadTime: '2,5', tiers: const [TierRow('', '')], lang: 'es');
      expect(v.fields, {TermsIssue.moq, TermsIssue.leadTime, TermsIssue.needTier});
    });
    test('form → girdi: boş satırlar atılır', () {
      final t = termsFrom(
        moq: '500',
        leadTime: '25',
        tiers: const [TierRow('500', '4,10'), TierRow('', ''), TierRow('1.000', '3,85')],
        lang: 'es',
      );
      expect(t.moq, 500);
      expect(t.leadTimeDays, 25);
      expect(t.tiers.map((x) => x.minQty), [500, 1000]);
      expect(t.tiers.last.priceUsd, 3.85);
    });
    test('indirim yüzdesi', () {
      expect(tierDiscountPct(4, 3), closeTo(25, 1e-9));
      expect(tierDiscountPct(4, 4), isNull);
    });
  });
}
