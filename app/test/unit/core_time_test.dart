import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:trato/domain/catalog_admin.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/domain/notifications.dart';

/// Zaman damgaları yerel saatte gösterilir. Saat dilimi makineden alınmaz:
/// sonda ayrı bir `dart` sürecinde açıkça verilen TZ ile çalışır.
Future<List<String>> _probe(String tz) async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
  final r = await Process.run('$root/bin/dart', ['run', 'test/tool/tz_probe.dart'], environment: {'TZ': tz});
  expect(r.exitCode, 0, reason: '${r.stderr}');
  // Yalnız `TZ|` önekli satırlar ("Running build hooks…" gibi derleme çıktısı aynı satıra yapışabilir).
  return [for (final m in RegExp(r'TZ\|([^\n]*)').allMatches(r.stdout as String)) m.group(1)!];
}

void main() {
  test('Caracas (UTC−4): 02:30Z → önceki gün 22:30; gün ayracı "ayer"', () async {
    final out = await _probe('America/Caracas');
    expect(out, ['parsed false 2026-12-4 22:30', 'fmt 22:30 | 4 dic 2026', 'utc 22:30 | 4 dic 2026', 'days 1']);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('Tokyo (UTC+9): 02:30Z → aynı gün 11:30', () async {
    final out = await _probe('Asia/Tokyo');
    expect(out, ['parsed false 2026-12-5 11:30', 'fmt 11:30 | 5 dic 2026', 'utc 11:30 | 5 dic 2026', 'days 0']);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('modeller sunucu damgasını yerel saate çevirir (anlık değer aynı)', () {
    const iso = '2026-12-05T02:30:00+00:00';
    final instant = DateTime.utc(2026, 12, 5, 2, 30);
    final m = Message.fromJson({
      'id': 'm1',
      'conversation_id': 'c1',
      'kind': 'text',
      'client_id': 'k1',
      'created_at': iso,
    }, myProfileId: null);
    final n = AppNotification.fromJson({'id': 'n1', 'kind': 'x', 'created_at': iso, 'read_at': iso});
    final r = SupplierReview.fromJson({'id': 'r1', 'created_at': iso});
    for (final t in [m.createdAt, n.createdAt, n.readAt!, r.createdAt]) {
      expect(t.isUtc, isFalse);
      expect(t.isAtSameMomentAs(instant), isTrue);
    }
  });
}
