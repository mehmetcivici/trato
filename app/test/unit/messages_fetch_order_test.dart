// Y4 (inceleme yanılmış: postgrest `order` varsayılanı azalan; bu test korur): 300'den uzun sohbette en YENİ mesajlar gelmeli (eski 300 değil); ekranda
// artan sırada. Yerel sahte REST sunucusu PostgREST `order`/`limit` kuralını uygular.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/supabase/supabase_backend.dart';

const _conv = '00000000-0000-4000-8000-0000000000c1';
const _total = 350;

Map<String, Object?> _row(int i) => {
  'id': 'm-$i',
  'conversation_id': _conv,
  'sender_id': null,
  'kind': 'text',
  'body': 'mensaje $i',
  'lang': 'es',
  'translations': <String, String>{},
  'client_id': 'k-$i',
  'created_at': DateTime.utc(2026, 11, 1).add(Duration(minutes: i)).toIso8601String(),
};

void main() {
  late HttpServer http;
  final queries = <String>[];

  setUp(() async {
    HttpOverrides.global = null;
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((r) async {
      await utf8.decoder.bind(r).join();
      Object? out = <Object>[];
      if (r.uri.path == '/rest/v1/messages') {
        queries.add(r.uri.query);
        final order = r.uri.queryParameters['order'] ?? '';
        final limit = int.tryParse(r.uri.queryParameters['limit'] ?? '') ?? 1000;
        var rows = [for (var i = 1; i <= _total; i++) _row(i)];
        if (order.contains('desc')) rows = rows.reversed.toList();
        out = rows.take(limit).toList();
      } else if (!r.uri.path.startsWith('/rest/v1/')) {
        r.response.statusCode = 404;
        out = null;
      }
      r.response.headers.set('x-supabase-api-version', '2024-01-01');
      if (out != null) {
        r.response.headers.contentType = ContentType.json;
        r.response.write(jsonEncode(out));
      }
      await r.response.close();
    });
  });
  tearDown(() => http.close(force: true));

  test('Y4: 350 mesajlık sohbette son 300 gelir, eskiden yeniye sıralı', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final url = 'http://127.0.0.1:${http.port}';
    final backend = SupabaseBackend(
      client: SupabaseClient(
        url,
        'anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
      ),
      cache: JsonCache(prefs),
      outboxStore: PrefsOutboxStore(prefs),
      webBaseUrl: url,
      timeout: const Duration(seconds: 5),
    );
    final list = await backend.watchMessages(_conv).firstWhere((l) => l.isNotEmpty);
    expect(queries.last, contains('limit=300'));
    expect(queries.last, contains('order=created_at.desc'));
    expect(list, hasLength(300));
    expect(list.last.body, 'mensaje $_total', reason: 'en yeni mesaj görünmeli');
    expect(list.first.body, 'mensaje ${_total - 299}');
    for (var i = 1; i < list.length; i++) {
      expect(list[i].createdAt.isAfter(list[i - 1].createdAt), isTrue);
    }
  });
}
