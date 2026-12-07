import 'package:flutter/widgets.dart';

import '../core/format.dart';
import '../domain/models.dart';
import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

const List<Locale> supportedLocales = [Locale('es'), Locale('tr'), Locale('en')];

/// Arayüz dili seçimi: kullanıcının kaydettiği dil → cihaz dillerinden
/// desteklenen ilki → es (varsayılan).
Locale resolveAppLocale({String? saved, List<Locale> device = const []}) {
  bool ok(String code) => supportedLocales.any((l) => l.languageCode == code);
  if (saved != null && ok(saved)) return Locale(saved);
  for (final d in device) {
    if (ok(d.languageCode)) return Locale(d.languageCode);
  }
  return const Locale('es');
}

extension L10nX on BuildContext {
  L10n get l => L10n.of(this);
  String get lang => Localizations.localeOf(this).languageCode;
  Fmt get fmt => Fmt(lang);
}

extension L10nHelpers on L10n {
  /// `1.200 ud`, `800 cajas`, `1.500 m²`.
  String qtyUnit(Fmt f, num qty, String unit) => '${f.qty(qty)} ${qty == 1 ? unitOne(unit) : unitMany(unit)}';

  /// Çok dilli alan, arayüz dilinden başlayarak geri düşer.
  String pick(LocalizedText t, String lang) => t.resolve(lang);

  /// Yanıt süresi: `~45 min`, `~2 h`, `~1,5 h`.
  String duration(Fmt f, int minutes) {
    if (minutes < 60) return durationMinutes(minutes);
    // Yarım saate yuvarla: 95 dk → ~1,5 h; 10 saatten sonra tam saat.
    final h = minutes >= 600 ? (minutes / 60).roundToDouble() : (minutes / 30).round() / 2;
    return durationHours(f.number(h, decimals: h % 1 == 0 ? 0 : 1));
  }

  /// Göreli zaman: `ahora`, `hace 5 min`, `hace 3 h`, `ayer`, `hace 4 días`.
  String ago(DateTime then, DateTime now) {
    final diff = now.difference(then);
    if (diff.inMinutes < 1) return justNow;
    if (diff.inMinutes < 60) return minutesAgo(diff.inMinutes);
    final days = Fmt.daysBetween(then, now);
    if (days == 0) return hoursAgo(diff.inHours);
    return daysAgo(days);
  }

  /// Mesaj listesi zaman sütunu: bugün `14:05`, dün `Ayer`, sonra `3 dic`.
  String stamp(Fmt f, DateTime then, DateTime now) {
    final days = Fmt.daysBetween(then, now);
    if (days == 0) return f.time(then);
    if (days == 1) return yesterday;
    return f.dateShort(then);
  }

  String portName(String code, List<Port> ports) =>
      ports.where((p) => p.code == code).map((p) => p.name).firstOrNull ?? code;
}

/// Dil seçicide her dil kendi adıyla yazılır (çeviri değil, veri).
const Map<String, String> languageEndonyms = {'es': 'Español', 'tr': 'Türkçe', 'en': 'English'};
