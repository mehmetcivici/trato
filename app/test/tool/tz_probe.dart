// ignore_for_file: avoid_print
// Saat dilimi sondası: `TZ=<dilim> dart run test/tool/tz_probe.dart` — saf Dart
// (Flutter'sız) olduğu için ayrı süreçte, verilen dilimle çalışır.
// Çıktı: sabit UTC damgalarının yerel gün/saat gösterimi (bkz. core_time_test).
import 'package:intl/date_symbol_data_local.dart';
import 'package:trato/core/format.dart';
import 'package:trato/core/time.dart';

Future<void> main() async {
  await initializeDateFormatting();
  final f = Fmt('es');
  final t = parseTimestamp('2026-12-05T02:30:00+00:00');
  print('TZ|parsed ${t.isUtc} ${t.year}-${t.month}-${t.day} ${t.hour}:${t.minute}');
  print('TZ|fmt ${f.time(t)} | ${f.date(t)}');
  // Biçimleyici UTC DateTime'ı da yerel gösterir (savunma).
  final u = DateTime.utc(2026, 12, 5, 2, 30);
  print('TZ|utc ${f.time(u)} | ${f.date(u)}');
  // Gün ayracı: yerel takvim günü farkı ("hoy"/"ayer").
  print('TZ|days ${Fmt.daysBetween(u, DateTime(2026, 12, 5, 12))}');
}
