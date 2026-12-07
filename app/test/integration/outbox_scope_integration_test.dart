@Tags(['integration'])
library;

// Güvenlik D4, gerçek yerel Supabase'e karşı: ortak cihazda A'nın çevrimdışı
// kuyruğa giren mesajı, A çıkıp aynı sohbetin karşı tarafı B girince B'nin
// oturumuyla GÖNDERİLMEZ (eski kodda B katılımcı olduğu için gönderilirdi).
//
//   flutter test --tags integration --dart-define=INTEGRATION=true test/integration/outbox_scope_integration_test.dart
//
// Yalnız bu testin açtığı benzersiz kullanıcılara yazar; veritabanı sıfırlanmaz.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/core/ids.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/data/supabase/supabase_backend.dart';
import 'package:trato/domain/models.dart';

const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://127.0.0.1:59321');
const _key = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH',
);
const _enabled = bool.fromEnvironment('INTEGRATION');
const _password = 'Prueba2026!';

final _run = 'ob${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
final _backends = <SupabaseBackend>[];
bool _up = false;

SupabaseBackend _backend(SharedPreferences prefs) {
  final b = SupabaseBackend(
    client: SupabaseClient(
      _url,
      _key,
      authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
    ),
    cache: JsonCache(prefs),
    outboxStore: PrefsOutboxStore(prefs),
    webBaseUrl: 'http://127.0.0.1:9', // çeviri ucu yok; gönderim sonrası istek sessizce düşer
    timeout: const Duration(seconds: 20),
  );
  _backends.add(b);
  return b;
}

String _email(AccountRole role) => 'it-$_run-${role.wire}@trato.test';

Future<SupabaseBackend> _newUser(SharedPreferences prefs, AccountRole role) async {
  final b = _backend(prefs);
  await b.signUp(email: _email(role), password: _password);
  await b.completeOnboarding(
    role: role,
    fullName: 'D4 $_run',
    companyName: 'D4 ${role.wire} $_run',
    region: role == AccountRole.buyer ? 'Carabobo' : 'Mersin',
    city: role == AccountRole.buyer ? 'Valencia' : 'Tarsus',
    locale: role == AccountRole.buyer ? 'es' : 'tr',
  );
  return b;
}

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    if (!_enabled) return;
    try {
      final s = await Socket.connect('127.0.0.1', Uri.parse(_url).port, timeout: const Duration(seconds: 2));
      s.destroy();
      _up = true;
    } catch (_) {
      _up = false;
    }
  });

  tearDownAll(() async {
    for (final b in _backends) {
      await b.dispose();
    }
  });

  test(
    'A kuyruğa mesaj → çıkış → B (sohbetin karşı tarafı) girer → hiçbir şey gönderilmez, yerel veri temiz',
    () async {
      if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');
      SharedPreferences.setMockInitialValues({});
      final ownPrefs = await SharedPreferences.getInstance();
      // A ve B kendi cihazlarında (sohbeti kurmak ve sonucu sunucudan okumak için).
      final a = await _newUser(ownPrefs, AccountRole.buyer);
      final b = await _newUser(ownPrefs, AccountRole.supplier);
      final conv = await a.startConversation(b.context.account!.companyId);

      // Ortak cihaz: ayrı disk (prefs) + ayrı istemci.
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final shared = _backend(prefs);
      await shared.signIn(email: _email(AccountRole.buyer), password: _password);
      final aId = shared.context.account!.profileId;
      await shared.watchRfqBoard().first;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(prefs.getKeys().where((k) => k.startsWith('cache.v1.u.')), isNotEmpty);

      await shared.debugSetNetwork(up: false);
      final clientId = uuidV4();
      await shared.send(
        OutgoingMessage(
          conversationId: conv,
          clientId: clientId,
          body: 'D4: mensaje pendiente de A ($_run)',
          lang: 'es',
          createdAt: DateTime.now(),
        ),
      );
      await shared.outbox.flush();
      expect(shared.outbox.pending.map((m) => m.clientId), [clientId]);
      expect(prefs.containsKey('outbox.v2.$aId'), isTrue);

      await shared.signOut();
      expect(shared.context.signedIn, isFalse);
      expect(shared.outbox.pending, isEmpty);
      expect(prefs.getKeys().where((k) => k.startsWith('outbox.') || k.startsWith('cache.v1.u.')), isEmpty);

      await shared.debugSetNetwork(up: true);
      await shared.signIn(email: _email(AccountRole.supplier), password: _password);
      expect(shared.context.role, AccountRole.supplier);
      await shared.outbox.flush();
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(shared.outbox.pending, isEmpty);

      // Sunucu: sohbette bu client_id ile hiçbir satır yok (ne A ne B adına).
      final seenByB = await b.watchMessages(conv).first;
      expect(seenByB.where((m) => m.clientId == clientId), isEmpty);
      final seenByA = await a.watchMessages(conv).first;
      expect(seenByA.where((m) => m.clientId == clientId), isEmpty);
      // Ortak cihazda B'nin sohbet görünümünde de A'nın yerel mesajı yok.
      final local = await shared.watchMessages(conv).first;
      expect(local.where((m) => m.clientId == clientId), isEmpty);
      await shared.signOut();
    },
  );
}
