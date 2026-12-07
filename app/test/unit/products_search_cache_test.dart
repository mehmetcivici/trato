// İnceleme O3: tüm aramalar tek `products.search` önbellek anahtarını paylaşıyordu;
// yeni arama önce eski aramanın sonuçlarını `fromCache` olarak gösteriyordu.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/supabase/supabase_backend.dart';
import 'package:trato/domain/models.dart';

void main() {
  late HttpServer http;
  final rows = File('test/fixtures_json/list_products.json').readAsStringSync();

  setUp(() async {
    HttpOverrides.global = null;
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      String out = '[]';
      if (r.uri.path == '/rest/v1/rpc/list_products') {
        final q = (jsonDecode(body) as Map<String, dynamic>)['p_query'];
        out = q == 'mesa' ? rows : '[]';
      }
      r.response.headers.set('x-supabase-api-version', '2024-01-01');
      r.response.headers.contentType = ContentType.json;
      r.response.write(out);
      await r.response.close();
    });
  });
  tearDown(() => http.close(force: true));

  test('O3: yeni arama önceki aramanın sonuçlarını önbellekten göstermez', () async {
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
    final a = await backend.watchProducts(const ProductQuery(query: 'mesa')).first;
    expect(a.value.items, isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final b = await backend.watchProducts(const ProductQuery(query: 'zzz')).first;
    expect(b.fromCache, isFalse, reason: 'başka aramanın önbelleği gösterildi');
    expect(b.value.items, isEmpty);
  });
}
