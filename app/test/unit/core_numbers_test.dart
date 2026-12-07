import 'package:flutter_test/flutter_test.dart';
import 'package:trato/core/numbers.dart';

/// Ortak sayı girişi ayrıştırıcısı: es/tr `1.234,5`, en `1,234.5`.
/// Belirsiz ya da yerel ayara uymayan girdi sayıya dönüşmez (NaN → doğrulama hatası).
void main() {
  const inputs = ['0,4', '0.4', '1.000', '1,000', '1.000,5', '1,000.5', '4,0', '', ' ', 'abc', '-1', '1e3'];

  // null = boş, nan = geçersiz/belirsiz (doğrulama hatası).
  const nan = double.nan;
  final expected = <String, List<double?>>{
    //        0,4  0.4  1.000  1,000 1.000,5 1,000.5 4,0  ''    ' '   abc  -1  1e3
    'es': [0.4, nan, 1000, 1, 1000.5, nan, 4, null, null, nan, -1, nan],
    'tr': [0.4, nan, 1000, 1, 1000.5, nan, 4, null, null, nan, -1, nan],
    'en': [nan, 0.4, 1, 1000, nan, 1000.5, nan, null, null, nan, -1, nan],
  };

  for (final lang in expected.keys) {
    group('parseDecimal $lang', () {
      for (var i = 0; i < inputs.length; i++) {
        final input = inputs[i];
        final want = expected[lang]![i];
        test(
          '"$input" → ${want == null
              ? 'boş'
              : want.isNaN
              ? 'hata'
              : want}',
          () {
            final got = parseDecimal(input, lang);
            if (want == null) {
              expect(got, isNull);
            } else if (want.isNaN) {
              expect(got, isNotNull);
              expect(got!.isNaN, isTrue, reason: '"$input" ($lang) belirsiz/geçersiz; $got olmamalı');
              expect(tryParseDecimal(input, lang), isNull);
              expect(checkDecimal(input, lang), DecimalIssue.invalid);
            } else {
              expect(got, closeTo(want, 1e-9));
              expect(tryParseDecimal(input, lang), closeTo(want, 1e-9));
              expect(checkDecimal(input, lang), isNull);
            }
          },
        );
      }
    });
  }

  test('ek durumlar', () {
    // es/tr: noktalı yazım yalnız geçerli binlik gruplamasıysa kabul (ondalık değil).
    expect(parseDecimal('0.580', 'es')!.isNaN, isTrue, reason: '0.580 binlik olamaz; 580 olmamalı');
    expect(parseDecimal('4.82', 'es')!.isNaN, isTrue);
    expect(parseDecimal('1.5', 'es')!.isNaN, isTrue);
    expect(parseDecimal('1.000.000', 'tr'), 1000000);
    expect(parseDecimal('12.34,5', 'es')!.isNaN, isTrue, reason: 'bozuk gruplama');
    expect(parseDecimal('1,2,3', 'es')!.isNaN, isTrue, reason: 'iki ondalık işareti');
    expect(parseDecimal('2,5', 'es'), 2.5);
    expect(parseDecimal(',5', 'es'), 0.5);
    expect(parseDecimal('\$ 3,60', 'es'), 3.6);
    expect(parseDecimal('1 234,5', 'es'), 1234.5, reason: 'boşluk yok sayılır');
    expect(parseDecimal('1 234,5', 'es'), 1234.5);
    expect(parseDecimal('0,045', 'tr'), 0.045);
    // en
    expect(parseDecimal('2.5', 'en'), 2.5);
    expect(parseDecimal('1,234,567.25', 'en'), 1234567.25);
    expect(parseDecimal('0,580', 'en')!.isNaN, isTrue);
    expect(parseDecimal('1.2.3', 'en')!.isNaN, isTrue);
    // Bilinmeyen dil es kuralını izler.
    expect(parseDecimal('1.000,5', 'pt'), 1000.5);
    expect(parseDecimal(null, 'es'), isNull);
    expect(checkDecimal('  ', 'es'), DecimalIssue.empty);
  });

  test('formatDecimalInput geri okunur', () {
    for (final lang in ['es', 'tr', 'en']) {
      for (final v in [0.4, 4.0, 2.5, 1000.0, 1234.5, 0.0425, 0.58]) {
        expect(parseDecimal(formatDecimalInput(v, lang), lang), closeTo(v, 1e-9), reason: '$v $lang');
      }
    }
    expect(formatDecimalInput(1000, 'es'), '1000');
    expect(formatDecimalInput(3.85, 'es'), '3,85');
    expect(formatDecimalInput(2.5, 'en'), '2.5');
    expect(formatDecimalInput(null, 'en'), '');
  });
}
