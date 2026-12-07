// İnceleme O1: A çıkıp B girince açık kalan akışlar B'nin verisini A'nın
// `u.<A>.` önbellek anahtarına yazmamalı (A sonra çevrimdışı açınca B'nin
// siparişlerini görürdü).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/supabase/supabase_backend.dart';

import '../fake_supabase.dart';

Future<void> _settle([int ms = 400]) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late FakeSupabase server;
  setUp(() async {
    HttpOverrides.global = null;
    server = await FakeSupabase.start();
  });
  tearDown(() => server.close());

  test('oturum değişince eski akış eski kullanıcının anahtarına yazmaz', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final backend = SupabaseBackend(
      client: SupabaseClient(
        server.url,
        'anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
      ),
      cache: JsonCache(prefs),
      outboxStore: PrefsOutboxStore(prefs),
      webBaseUrl: server.url,
      timeout: const Duration(seconds: 5),
    );
    await _settle(50);
    await backend.signIn(email: 'a@trato.test', password: 'secreto123');
    final sub = backend.watchOrders().listen((_) {});
    final conv = backend.watchConversations().listen((_) {});
    await _settle();
    bool hasA() => prefs.getKeys().any((k) => k.startsWith('cache.v1.u.${FakeSupabase.userA}.'));
    expect(hasA(), isTrue);

    await backend.signOut();
    await _settle();
    expect(hasA(), isFalse, reason: 'çıkışta A önbelleği silinir');

    await backend.signIn(email: 'b@trato.test', password: 'secreto123');
    await _settle(800);
    expect(hasA(), isFalse, reason: "B'nin verisi A'nın anahtarına yazıldı");
    await sub.cancel();
    await conv.cancel();
  });
}
