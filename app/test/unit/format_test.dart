import 'package:flutter_test/flutter_test.dart';
import 'package:trato/core/format.dart';

void main() {
  group('Fmt es', () {
    final f = Fmt('es');

    test('sayı: nokta binlik, virgül ondalık (4 hanede de gruplanır)', () {
      expect(f.number(1234.56, decimals: 2), '1.234,56');
      expect(f.number(1234), '1.234');
      expect(f.number(1234567.891, decimals: 2), '1.234.567,89');
      expect(f.number(-1234.5, decimals: 2), '-1.234,50');
      expect(f.number(999), '999');
    });

    test('USD: 1 \$ altı 3 hane, üstü 2 hane', () {
      expect(f.usd(4.1), r'$4,10');
      expect(f.usd(1234.5), r'$1.234,50');
      expect(f.usd(0.038), r'$0,038');
      expect(f.usdWhole(13158.4), r'$13.158');
    });

    test('Bs., m³, miktar, yüzde', () {
      expect(f.ves(2608623.99), 'Bs. 2.608.623,99');
      expect(f.cbm(41.5), '41,5 m³');
      expect(f.qty(1200), '1.200');
      expect(f.qty(1.44), '1,44');
      expect(f.pct(16), '16 %');
      expect(f.pct(0.5), '0,5 %');
    });

    test('tarih: 5 dic 2026', () {
      expect(f.date(DateTime(2026, 12, 5)), '5 dic 2026');
      expect(f.dateShort(DateTime(2026, 12, 5)), '5 dic');
      expect(f.time(DateTime(2026, 12, 5, 9, 7)), '09:07');
    });
  });

  group('Fmt tr / en', () {
    test('tr: 1.234,56 · %16 · 5 Ara 2026', () {
      final f = Fmt('tr');
      expect(f.number(1234.56, decimals: 2), '1.234,56');
      expect(f.pct(16), '%16');
      expect(f.pct(-6.1), '-%6,1');
      expect(f.date(DateTime(2026, 12, 5)), '5 Ara 2026');
    });

    test('en: 1,234.56 · 16% · 5 Dec 2026', () {
      final f = Fmt('en');
      expect(f.number(1234.56, decimals: 2), '1,234.56');
      expect(f.usd(4.1), r'$4.10');
      expect(f.pct(16), '16%');
      expect(f.date(DateTime(2026, 12, 5)), '5 Dec 2026');
    });

    test('desteklenmeyen dil es biçimine düşer', () {
      expect(Fmt('fr').lang, 'es');
      expect(Fmt('fr').number(1234.5, decimals: 1), '1.234,5');
    });
  });

  test('daysBetween takvim günü sayar (saat değil)', () {
    expect(Fmt.daysBetween(DateTime(2026, 12, 5, 23, 59), DateTime(2026, 12, 6, 0, 1)), 1);
    expect(Fmt.daysBetween(DateTime(2026, 12, 5, 11), DateTime(2026, 12, 11)), 6);
    expect(Fmt.daysBetween(DateTime(2026, 12, 5), DateTime(2026, 12, 5, 18)), 0);
  });
}
