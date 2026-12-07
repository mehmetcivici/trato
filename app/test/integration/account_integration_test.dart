@Tags(['integration'])
library;

// Bildirim + hesap ayarları: gerçek yerel Supabase (593xx). Yalnız yeni açılan
// benzersiz kullanıcılar (`ac-…@trato.test`); demo hesaplarına dokunulmaz.
//   flutter test --tags integration --dart-define=INTEGRATION=true test/integration/account_integration_test.dart
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/supabase/supabase_backend.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/domain/notifications.dart';

const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://127.0.0.1:59321');
const _key = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH',
);
const _enabled = bool.fromEnvironment('INTEGRATION');
final _run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
final _backends = <SupabaseBackend>[];
late JsonCache _cache;
bool _up = false;

Future<SupabaseBackend> _user(AccountRole role, String name) async {
  final b = SupabaseBackend(
    client: SupabaseClient(
      _url,
      _key,
      authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
    ),
    cache: _cache,
    outboxStore: MemoryOutboxStore(),
    webBaseUrl: 'http://127.0.0.1:3100',
    timeout: const Duration(seconds: 20),
  );
  _backends.add(b);
  await b.signUp(email: 'ac-$_run-${role.wire}@trato.test', password: 'Prueba2026!');
  await b.completeOnboarding(
    role: role,
    fullName: '$name $_run',
    companyName: '$name AC $_run',
    region: role == AccountRole.buyer ? 'Carabobo' : 'Mersin',
    city: role == AccountRole.buyer ? 'Valencia' : 'Tarsus',
    locale: 'es',
  );
  return b;
}

Future<T> _until<T>(Stream<T> s, bool Function(T) ok) => s.firstWhere(ok).timeout(const Duration(seconds: 20));

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    _cache = JsonCache(await SharedPreferences.getInstance());
    if (!_enabled) return;
    try {
      (await Socket.connect('127.0.0.1', Uri.parse(_url).port, timeout: const Duration(seconds: 2))).destroy();
      _up = true;
    } catch (_) {}
  });
  tearDownAll(() async {
    for (final b in _backends) {
      await b.dispose();
    }
  });

  late SupabaseBackend buyer;
  late SupabaseBackend supplier;
  late String conv;

  test('teklif → alıcıda bildirim Realtime ile düşer → rota → okundu → sayaç azalır', () async {
    if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : 'INTEGRATION=true verilmedi');
    buyer = await _user(AccountRole.buyer, 'Comprador');
    supplier = await _user(AccountRole.supplier, 'Proveedor');
    conv = await buyer.startConversation(supplier.context.account!.companyId);

    final stream = buyer.watchNotifications().asBroadcastStream();
    final initial = await stream.first; // abonelik açıldı
    expect(initial, isEmpty);

    await supplier.client.rpc<dynamic>(
      'send_quote',
      params: {
        'p_conversation': conv,
        'p_quote': {'incoterm': 'FOB', 'origin_port': 'TRMER', 'dest_port': 'VELAG', 'lead_time_days': 20},
        'p_items': [
          {'description': 'Termo 1 L', 'qty': 100, 'unit': 'pcs', 'unit_price_usd': 4.1, 'cbm': 2.5},
        ],
      },
    );
    final got = await _until(stream, (l) => l.any((n) => n.kind == NotificationKind.quoteReceived));
    final n = got.firstWhere((n) => n.kind == NotificationKind.quoteReceived);
    expect(n.isRead, isFalse);
    expect(n.str('conversation_id'), conv);
    expect(n.number('total_usd'), closeTo(410, 0.01));
    expect(notificationRoute(n), '/mensajes/$conv');

    final ctx = await buyer.refreshContext();
    expect(ctx.unreadNotifications, 1);

    await buyer.markNotificationRead(n.id);
    final after = await _until(stream, (l) => l.every((x) => x.isRead));
    expect(after, isNotEmpty);
    expect((await buyer.refreshContext()).unreadNotifications, 0);
  });

  test('tümünü okundu yap', () async {
    if (!_up) return markTestSkipped('atlandı');
    await supplier.client.rpc<dynamic>(
      'send_quote',
      params: {
        'p_conversation': conv,
        'p_quote': {'incoterm': 'FOB', 'origin_port': 'TRMER', 'dest_port': 'VELAG'},
        'p_items': [
          {'description': 'Termo 2 L', 'qty': 10, 'unit': 'pcs', 'unit_price_usd': 9, 'cbm': 0.5},
        ],
      },
    );
    await _until(buyer.watchNotifications(), (l) => l.any((n) => !n.isRead));
    await buyer.markAllNotificationsRead();
    await _until(buyer.watchNotifications(), (l) => l.isNotEmpty && l.every((n) => n.isRead));
    expect((await buyer.refreshContext()).unreadNotifications, 0);
  });

  test('profil + dil + data_saver yaz/oku', () async {
    if (!_up) return markTestSkipped('atlandı');
    await buyer.updateProfile(fullName: 'Ana Prueba $_run', phone: '+584141234567', whatsapp: '+584121112233');
    await buyer.saveLocale('tr');
    await buyer.saveDataSaver(true);
    final ctx = await buyer.refreshContext();
    final a = ctx.account!;
    expect(a.fullName, 'Ana Prueba $_run');
    expect(a.phone, '+584141234567');
    expect(a.whatsapp, '+584121112233');
    expect(a.locale, 'tr');
    expect(ctx.dataSaver, isTrue);
    // Gerçekten kalıcı: ayrı bir istemciyle giriş yapıp oku.
    final again = await _user2();
    expect(again.context.account!.locale, 'tr');
    expect(again.context.dataSaver, isTrue);
    await buyer.saveDataSaver(false);
    expect((await buyer.refreshContext()).dataSaver, isFalse);
  });
}

Future<SupabaseBackend> _user2() async {
  final b = SupabaseBackend(
    client: SupabaseClient(
      _url,
      _key,
      authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
    ),
    cache: _cache,
    outboxStore: MemoryOutboxStore(),
    webBaseUrl: 'http://127.0.0.1:3100',
  );
  _backends.add(b);
  await b.signIn(email: 'ac-$_run-buyer@trato.test', password: 'Prueba2026!');
  return b;
}
