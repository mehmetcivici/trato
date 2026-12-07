import 'package:intl/intl.dart';

/// Arayüz dili için sayı, para, tarih biçimleyici.
///
/// es ve tr: `1.234,56`; en: `1,234.56`. Tarih: es `5 dic 2026`,
/// tr `5 Ara 2026`, en `5 Dec 2026`. Ayırıcılar CLDR yerine burada sabittir:
/// CLDR es'de 4 haneli sayılar gruplanmaz (`1234`), ticari belgelerde ise
/// `1.234` beklenir.
class Fmt {
  Fmt(String lang) : lang = const {'es', 'tr', 'en'}.contains(lang) ? lang : 'es';

  final String lang;

  bool get _en => lang == 'en';
  String get _group => _en ? ',' : '.';
  String get _decimal => _en ? '.' : ',';

  /// [decimals] sabit; [trim] true ise sondaki sıfırlar atılır.
  String number(num value, {int decimals = 0, bool trim = false}) {
    final negative = value < 0;
    final fixed = value.abs().toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts[0];
    var frac = parts.length > 1 ? parts[1] : '';
    if (trim) frac = frac.replaceFirst(RegExp(r'0+$'), '');

    final b = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) b.write(_group);
      b.write(intPart[i]);
    }
    final s = frac.isEmpty ? b.toString() : '$b$_decimal$frac';
    return negative ? '-$s' : s;
  }

  /// Birim fiyat: 1 $'ın altında 3 hane (`$0,038`), üstünde 2 hane.
  String usd(num value) {
    final d = value.abs() < 1 && value != 0 ? 3 : 2;
    return '\$${number(value, decimals: d)}';
  }

  /// Toplam tutar: kuruşsuz, büyük rakamlarda okunaklı (`$13.158`).
  String usdWhole(num value) => '\$${number(value.round())}';

  String ves(num value) => 'Bs. ${number(value, decimals: 2)}';

  /// Adet/miktar: tam sayıysa ondalıksız, değilse en çok 2 hane.
  String qty(num value) => number(value, decimals: 2, trim: true);

  String cbm(num value) => '${number(value, decimals: 1)} m³';

  /// es `16 %` (RAE), tr `%16`, en `16%`.
  String pct(num value) {
    final sign = value < 0 ? '-' : '';
    final abs = value.abs();
    final n = number(abs, decimals: abs % 1 == 0 ? 0 : 1);
    return switch (lang) {
      'tr' => '$sign%$n',
      'en' => '$sign$n%',
      _ => '$sign$n\u00a0%',
    };
  }

  String _clean(String s) => s.replaceAll('.', '');

  /// `5 dic 2026`
  /// Tarih/saat her zaman yerel saatle yazılır (UTC DateTime gelse bile).
  String date(DateTime d) => _clean(DateFormat('d MMM y', lang).format(d.toLocal()));

  /// `5 dic`
  String dateShort(DateTime d) => _clean(DateFormat('d MMM', lang).format(d.toLocal()));

  /// `14:05`
  String time(DateTime d) => DateFormat('HH:mm', lang).format(d.toLocal());

  /// `5 dic, 14:05`
  String dateTime(DateTime d) => '${dateShort(d)}, ${time(d)}';

  /// Gün farkı (takvim günü; saat değil).
  static int daysBetween(DateTime from, DateTime to) {
    final f = from.toLocal(), t = to.toLocal();
    final a = DateTime(f.year, f.month, f.day);
    final b = DateTime(t.year, t.month, t.day);
    return (b.difference(a).inHours / 24).round();
  }
}
