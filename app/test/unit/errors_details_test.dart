// Arka uç 20261206000004: invalid_input `details` taşıyor; details doluysa genel
// "Revise los datos" yerine doğru metin. (invalid_port/invalid_cbm'nin ayrıntılı
// metinleri ortak konteyner içindi; 7 Ara 2026'da kalktı → genel metin.)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/l10n/errors.dart';
import 'package:trato/l10n/gen/app_localizations.dart';

void main() {
  late L10n es;
  setUpAll(() async => es = await L10n.delegate.load(const Locale('es')));

  test('invalid_input + amount_usd → bakiye aşımı', () {
    expect(describeError(es, const RepoException('invalid_input', 'amount_usd')), es.errAmountOverBalance);
  });
  test('invalid_input + freight_usd → FOB/EXW navlun', () {
    expect(describeError(es, const RepoException('invalid_input', 'freight_usd')), es.errFreightNotAllowed);
  });
  test('invalid_port / invalid_cbm + details → genel metin (konteynere özgü metin yok)', () {
    expect(describeError(es, const RepoException('invalid_port', 'VEMAR')), es.errInvalidInput);
    expect(describeError(es, const RepoException('invalid_cbm', '12.5')), es.errInvalidInput);
  });
  test('details yoksa genel metin', () {
    expect(describeError(es, const RepoException('invalid_cbm')), es.errInvalidInput);
    expect(describeError(es, const RepoException('invalid_input')), es.errInvalidInput);
  });
}
