import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/data/supabase/supabase_backend.dart';
import 'package:trato/l10n/errors.dart';
import 'package:trato/l10n/gen/app_localizations_es.dart';

import '../fake_supabase.dart';
import '../helpers.dart';

Matcher _code(String code) => throwsA(isA<RepoException>().having((e) => e.code, 'code', code));

void main() {
  group('SupabaseBackend.changePassword (sahte yerel sunucu)', () {
    late FakeSupabase server;
    late SupabaseBackend backend;

    setUp(() async {
      HttpOverrides.global = null;
      server = await FakeSupabase.start();
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      backend = SupabaseBackend(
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
    });
    tearDown(() async {
      await backend.dispose();
      await server.close();
    });

    test('mutlu yol: yeni şifre Auth\'a gider', () async {
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      await backend.changePassword('otraClave456');
      expect(server.passwordUpdates, ['otraClave456']);
      expect(server.password, 'otraClave456');
    });

    test('oturum yoksa istek gitmez: not_authenticated', () async {
      await expectLater(backend.changePassword('otraClave456'), _code('not_authenticated'));
      expect(server.passwordUpdates, isEmpty);
    });

    test('aynı şifre: same_password (weak_password DEĞİL)', () async {
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      await expectLater(backend.changePassword('secreto123'), _code('same_password'));
    });

    test('eski GoTrue (kodsuz yanıt) aynı şifre iletisi de same_password', () async {
      server.legacyErrors = true;
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      await expectLater(backend.changePassword('secreto123'), _code('same_password'));
    });

    test('zayıf şifre: weak_password (kodlu ve kodsuz)', () async {
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      await expectLater(backend.changePassword('abc'), _code('weak_password'));
      server.legacyErrors = true;
      await expectLater(backend.changePassword('abc'), _code('weak_password'));
    });

    test('yeniden kimlik doğrulama gerekir: reauthentication_needed + anlamlı metin (kodlu ve kodsuz)', () async {
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      server.requireReauth = true;
      await expectLater(backend.changePassword('otraClave456'), _code('reauthentication_needed'));
      server.legacyErrors = true;
      await expectLater(backend.changePassword('otraClave456'), _code('reauthentication_needed'));
      final l = L10nEs();
      expect(describeError(l, const RepoException('reauthentication_needed')), l.errReauthNeeded);
      expect(l.errReauthNeeded, isNot(l.errUnknown));
    });

    test('sunucu hatası: unknown', () async {
      await backend.signIn(email: 'a@trato.test', password: 'secreto123');
      server.failPasswordWith = 500;
      await expectLater(backend.changePassword('otraClave456'), _code('unknown'));
    });
  });

  group('FixtureBackend.changePassword', () {
    test('aynı şifre reddedilir, farklısı kabul edilir; oturumsuz reddedilir', () async {
      final b = FixtureBackend(clock: testClock, latency: Duration.zero, auth: AuthStart.anonymous);
      await expectLater(b.changePassword('otraClave456'), _code('not_authenticated'));
      await b.signIn(email: 'comprador@trato.test', password: 'secreto123');
      await expectLater(b.changePassword('secreto123'), _code('same_password'));
      await b.changePassword('otraClave456');
      await expectLater(b.changePassword('otraClave456'), _code('same_password'));
      await b.dispose();
    });
  });

  test('describeError: same_password kendi iletisiyle', () {
    final l = L10nEs();
    expect(describeError(l, const RepoException('same_password')), l.errSamePassword);
    expect(describeError(l, const RepoException('same_password')), isNot(l.errWeakPassword));
  });
}
