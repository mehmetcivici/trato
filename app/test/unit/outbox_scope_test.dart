// Güvenlik D4: çıkışta kalan yerel veri. Giden kuyruk kullanıcıya bağlı,
// çıkışta kuyruk + `u.<uid>.` önbellekleri silinir; A'nın bekleyen mesajı B
// oturumunda asla gönderilmez ya da görünmez; eski `outbox.v1` kaydı atılır.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/data/supabase/supabase_backend.dart';

import '../fake_supabase.dart';
import '../helpers.dart';

OutgoingMessage _msg(String clientId, String body, {String conv = 'c-denizli'}) =>
    OutgoingMessage(conversationId: conv, clientId: clientId, body: body, lang: 'es', createdAt: testNow);

/// Biraz bekle: `unawaited` disk/akış işleri bitsin.
Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  group('Outbox (yalın)', () {
    test('kuyruk sahibi oturumda değilse hiçbir şey gönderilmez', () async {
      var current = 'A';
      final sent = <String>[];
      final store = MemoryOutboxStore();
      final outbox = Outbox(store: store, sender: (m) async => sent.add(m.clientId), currentOwner: () => current);
      await outbox.bindTo('A');
      // Gönderim başarısız olsun diye önce B oturumunu taklit et.
      current = 'B';
      await outbox.enqueue(_msg('a-1', 'de A'));
      expect(await outbox.flush(), 0);
      expect(sent, isEmpty);

      // Kuyruk B'ye bağlanınca A'nın mesajı ne görünür ne gönderilir.
      await outbox.bindTo('B');
      expect(outbox.pending, isEmpty);
      expect(await outbox.flush(), 0);
      expect(sent, isEmpty);
      expect((await store.load('A')).map((m) => m.clientId), ['a-1']);
      expect(await store.load('B'), isEmpty);

      // A geri dönerse kendi kuyruğu kendi oturumunda gider.
      current = 'A';
      await outbox.bindTo('A');
      expect(await outbox.flush(), 1);
      expect(sent, ['a-1']);
      expect(await store.load('A'), isEmpty);
      await outbox.dispose();
    });

    test('gönderim sürerken kullanıcı değişirse sonuç yeni kullanıcının kuyruğuna yazılmaz', () async {
      var current = 'A';
      final gate = Completer<void>();
      final sent = <String>[];
      final store = MemoryOutboxStore();
      final outbox = Outbox(
        store: store,
        sender: (m) async {
          await gate.future;
          sent.add(m.clientId);
        },
        currentOwner: () => current,
      );
      await outbox.bindTo('A');
      await outbox.enqueue(_msg('a-1', 'uno'));
      await outbox.enqueue(_msg('a-2', 'dos'));
      final running = outbox.flush();
      await _settle();

      current = 'B';
      await outbox.bindTo('B');
      await outbox.enqueue(_msg('b-1', 'de B'));
      gate.complete();
      await running;
      await outbox.flush();

      // a-1 gönderimi zaten başlamıştı; a-2 B oturumunda GİTMEDİ.
      expect(sent, isNot(contains('a-2')));
      expect(sent.where((id) => id.startsWith('a-')), hasLength(lessThanOrEqualTo(1)));
      expect(outbox.pending.map((m) => m.clientId), isNot(contains('a-2')));
      expect((await store.load('A')).map((m) => m.clientId), contains('a-2'));
      expect(sent, contains('b-1'));
      await outbox.dispose();
    });

    test('discard: kullanıcının kuyruğu bellekten ve kayıttan silinir, başarısızlar da', () async {
      final store = MemoryOutboxStore();
      final outbox = Outbox(
        store: store,
        sender: (m) async => throw const RepoException('body_too_long'),
        isRetryable: (_) => false,
        currentOwner: () => 'A',
      );
      await outbox.bindTo('A');
      await outbox.enqueue(_msg('a-1', 'kalıcı hata'));
      await outbox.flush();
      expect(outbox.failed, hasLength(1));
      await outbox.enqueue(_msg('a-2', 'bekleyen'));
      expect(store.owners, contains('A'));

      await outbox.discard('A');
      expect(outbox.pending, isEmpty);
      expect(outbox.failed, isEmpty);
      expect(outbox.owner, isNull);
      expect(store.owners, isEmpty);
      await outbox.dispose();
    });
  });

  group('PrefsOutboxStore', () {
    test('eski outbox.v1 (sahibi belirsiz) atılır, hiçbir oturumda gönderilmez', () async {
      SharedPreferences.setMockInitialValues({
        'outbox.v1': jsonEncode([_msg('legacy-1', 'sahipsiz').toJson()]),
      });
      final prefs = await SharedPreferences.getInstance();
      final store = PrefsOutboxStore(prefs);
      final sent = <String>[];
      final outbox = Outbox(store: store, sender: (m) async => sent.add(m.clientId), currentOwner: () => 'A');
      await outbox.bindTo('A');
      expect(outbox.pending, isEmpty);
      expect(await outbox.flush(), 0);
      expect(sent, isEmpty);
      expect(prefs.containsKey('outbox.v1'), isFalse);
      await outbox.dispose();
    });

    test('her kullanıcının kaydı ayrı anahtarda; boş kuyruk anahtar bırakmaz; bozuk kayıt atılır', () async {
      SharedPreferences.setMockInitialValues({'outbox.v2.C': '{bozuk'});
      final prefs = await SharedPreferences.getInstance();
      final store = PrefsOutboxStore(prefs);
      await store.save('A', [_msg('a-1', 'x')]);
      await store.save('B', [_msg('b-1', 'y')]);
      expect(prefs.getKeys(), containsAll(['outbox.v2.A', 'outbox.v2.B']));
      expect((await store.load('A')).single.clientId, 'a-1');
      await store.save('B', const []);
      expect(prefs.containsKey('outbox.v2.B'), isFalse);
      await store.clear('A');
      expect(prefs.getKeys().where((k) => k.startsWith('outbox.')), ['outbox.v2.C']);
      expect(await store.load('C'), isEmpty);
      expect(prefs.containsKey('outbox.v2.C'), isFalse);
    });
  });

  group('FixtureBackend', () {
    test('A girer → kuyruğa mesaj → çıkar → B girer → kuyruk boş, hiçbir şey gönderilmez', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = PrefsOutboxStore(prefs);
      final backend = FixtureBackend(
        clock: testClock,
        latency: Duration.zero,
        outboxStore: store,
        auth: AuthStart.anonymous,
      );
      await backend.signIn(email: 'comprador@trato.test', password: 'secreto123');
      await backend.setOnline(false);
      await backend.send(_msg('a-1', 'Mensaje de A pendiente'));
      expect(backend.outbox.pending, hasLength(1));
      expect(prefs.getKeys().where((k) => k.startsWith('outbox.v2.')), hasLength(1));

      await backend.signOut();
      expect(backend.outbox.pending, isEmpty);
      expect(prefs.getKeys().where((k) => k.startsWith('outbox.')), isEmpty);

      await backend.signIn(email: 'proveedor@trato.test', password: 'secreto123');
      await backend.setOnline(true);
      await backend.outbox.flush();
      expect(backend.outbox.pending, isEmpty);
      final msgs = await backend.watchMessages('c-denizli').first;
      expect(msgs.where((m) => m.body == 'Mensaje de A pendiente'), isEmpty);
      expect(msgs.where((m) => m.clientId == 'a-1'), isEmpty);
      await backend.dispose();
    });

    test('oturumsuz gönderim reddedilir (not_authenticated)', () async {
      final backend = FixtureBackend(
        clock: testClock,
        latency: Duration.zero,
        outboxStore: MemoryOutboxStore(),
        auth: AuthStart.anonymous,
      );
      await expectLater(
        backend.send(_msg('x', 'y')),
        throwsA(isA<RepoException>().having((e) => e.code, 'code', 'not_authenticated')),
      );
      expect(backend.outbox.pending, isEmpty);
      await backend.dispose();
    });
  });

  group('SupabaseBackend (sahte yerel sunucu)', () {
    late FakeSupabase server;
    setUp(() async {
      HttpOverrides.global = null;
      server = await FakeSupabase.start();
    });
    tearDown(() => server.close());

    Future<(SupabaseBackend, SharedPreferences)> open(Map<String, Object> initial) async {
      SharedPreferences.setMockInitialValues(initial);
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
      await _settle();
      return (backend, prefs);
    }

    test(
      'A girer → çevrimdışı mesaj → çıkar → B girer → kuyruk boş, send_message hiç çağrılmaz, önbellek temiz',
      () async {
        final (backend, prefs) = await open({
          // Eski sürümden kalanlar: sahipsiz kuyruk + `u.` dışı kullanıcı önbellekleri.
          'outbox.v1': jsonEncode([_msg('legacy-1', 'sahipsiz').toJson()]),
          'cache.v1.containers.${FakeSupabase.userA}': '{"at":"2026-12-05T10:00:00.000","v":[]}',
          'cache.v1.rfqs.${FakeSupabase.userA}': '{"at":"2026-12-05T10:00:00.000","v":[]}',
        });
        expect(prefs.containsKey('outbox.v1'), isFalse);
        expect(
          prefs.getKeys().where((k) => k.startsWith('cache.v1.containers.') || k.startsWith('cache.v1.rfqs.')),
          isEmpty,
        );

        await backend.signIn(email: 'a@trato.test', password: 'secreto123');
        expect(backend.context.email, 'a@trato.test');
        await backend.watchRfqBoard().first;
        await backend.watchConversations().first;
        await _settle();
        final aCache = prefs.getKeys().where((k) => k.startsWith('cache.v1.u.${FakeSupabase.userA}.')).toSet();
        expect(
          aCache,
          containsAll(['cache.v1.u.${FakeSupabase.userA}.conversations', 'cache.v1.u.${FakeSupabase.userA}.rfqs']),
        );

        await backend.debugSetNetwork(up: false);
        await backend.send(_msg('a-1', 'Mensaje de A pendiente', conv: 'conv-a'));
        await backend.outbox.flush();
        expect(backend.outbox.pending.map((m) => m.clientId), ['a-1']);
        expect(prefs.containsKey('outbox.v2.${FakeSupabase.userA}'), isTrue);

        await backend.signOut();
        await _settle();
        expect(backend.outbox.pending, isEmpty);
        expect(prefs.getKeys().where((k) => k.startsWith('outbox.')), isEmpty);
        expect(prefs.getKeys().where((k) => k.startsWith('cache.v1.u.${FakeSupabase.userA}')), isEmpty);
        expect(backend.context.signedIn, isFalse);

        await backend.debugSetNetwork(up: true);
        await backend.signIn(email: 'b@trato.test', password: 'secreto123');
        expect(backend.context.email, 'b@trato.test');
        await backend.outbox.flush();
        await _settle();
        expect(backend.outbox.owner, FakeSupabase.userB);
        expect(backend.outbox.pending, isEmpty);
        expect(server.sendMessageCalls, isEmpty);
        final msgs = await backend.watchMessages('conv-a').first;
        expect(msgs.where((m) => m.clientId == 'a-1'), isEmpty);
        await backend.dispose();
      },
    );

    test('çıkış yapılmadan oturum B olursa A kuyruğu B ile gönderilmez, A dönünce A ile gider', () async {
      final (backend, prefs) = await open({});
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      await backend.debugSetNetwork(up: false);
      await backend.send(_msg('a-1', 'de A', conv: 'conv-a'));
      // Sunucu A'nın gönderimini geçici hatayla reddetsin (kuyrukta kalsın), sonra B'ye geç.
      server.holdSend = true;
      await backend.debugSetNetwork(up: true);
      await backend.outbox.flush();
      expect(backend.outbox.pending.map((m) => m.clientId), ['a-1']);
      await backend.signIn(email: 'b@trato.test', password: 'secreto123');
      await backend.outbox.flush();
      await _settle();
      expect(server.sendMessageCalls.where((c) => c.$1 == FakeSupabase.userB), isEmpty);
      expect(backend.outbox.pending, isEmpty);
      expect((await backend.watchMessages('conv-a').first).where((m) => m.clientId == 'a-1'), isEmpty);
      expect(prefs.containsKey('outbox.v2.${FakeSupabase.userA}'), isTrue);

      server.holdSend = false;
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      await backend.outbox.flush();
      await _settle();
      expect(backend.outbox.pending, isEmpty);
      expect(server.sendMessageCalls, isNotEmpty);
      expect(server.sendMessageCalls.every((c) => c == (FakeSupabase.userA, 'a-1')), isTrue);
      await backend.dispose();
    });

    test('ağ yokken çıkış: oturum yine kapanır, yerel veri yine silinir', () async {
      final (backend, prefs) = await open({});
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      await backend.watchRfqBoard().first;
      await backend.debugSetNetwork(up: false);
      await backend.send(_msg('a-1', 'de A', conv: 'conv-a'));
      server.failLogout = true;
      await backend.signOut();
      await _settle();
      expect(backend.context.signedIn, isFalse);
      expect(prefs.getKeys().where((k) => k.startsWith('outbox.') || k.startsWith('cache.v1.u.')), isEmpty);
      await backend.dispose();
    });
  });
}
