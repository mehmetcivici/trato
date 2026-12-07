@Tags(['integration'])
library;

// Gerçek yerel arka uca (supabase start, 593xx) karşı bütünleşme testleri.
//
//   flutter test --tags integration --dart-define=INTEGRATION=true
//
// `INTEGRATION=true` verilmezse (düz `flutter test`) ya da arka uç kapalıysa
// testler "atlandı" geçer: her çalıştırmada veritabanına kullanıcı açılmasın.
// Veritabanı sıfırlanmaz: testler kendi yeni kullanıcılarını (benzersiz
// e-posta) açar, demo verisine yazmaz.
import 'dart:async';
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
const _web = String.fromEnvironment('WEB_BASE_URL', defaultValue: 'http://127.0.0.1:3100');

final _run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
final _backends = <SupabaseBackend>[];
late JsonCache _cache;
bool _up = false;

Future<SupabaseBackend> _backend() async {
  final b = SupabaseBackend(
    client: SupabaseClient(
      _url,
      _key,
      authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
    ),
    cache: _cache,
    outboxStore: MemoryOutboxStore(),
    webBaseUrl: _web,
    timeout: const Duration(seconds: 20),
  );
  _backends.add(b);
  return b;
}

/// Akışta koşul sağlanana kadar bekler.
Future<T> _until<T>(Stream<T> stream, bool Function(T) ok, {Duration within = const Duration(seconds: 20)}) =>
    stream.firstWhere(ok).timeout(within);

/// Yeni kullanıcı + kayıt tamamlama.
Future<SupabaseBackend> _newUser(AccountRole role, String name) async {
  final b = await _backend();
  await b.signUp(email: 'it-$_run-${role.wire}@trato.test', password: 'Prueba2026!');
  expect(b.context.needsOnboarding, isTrue);
  await b.completeOnboarding(
    role: role,
    fullName: '$name $_run',
    companyName: '$name IT $_run',
    region: role == AccountRole.buyer ? 'Carabobo' : 'Mersin',
    city: role == AccountRole.buyer ? 'Valencia' : 'Tarsus',
    locale: role == AccountRole.buyer ? 'es' : 'tr',
  );
  return b;
}

void main() {
  setUpAll(() async {
    // flutter_test HTTP'yi taklit istemciyle engeller; gerçek ağ için kaldır.
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    _cache = JsonCache(await SharedPreferences.getInstance());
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

  late SupabaseBackend buyer;
  late SupabaseBackend supplier;
  late String conversationId;

  test('kayıt + kayıt tamamlama (alıcı ve tedarikçi, benzersiz e-posta)', () async {
    if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');
    buyer = await _newUser(AccountRole.buyer, 'Comprador');
    supplier = await _newUser(AccountRole.supplier, 'Proveedor');
    expect(buyer.context.role, AccountRole.buyer);
    expect(buyer.context.account!.region, 'Carabobo');
    expect(supplier.context.role, AccountRole.supplier);
    expect(supplier.context.account!.mainPort, 'TRMER');
  });

  test('giriş (demo alıcı) + my_context', () async {
    if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');
    final demo = await _backend();
    await demo.signIn(email: 'comprador@trato.test', password: 'Trato2026!');
    expect(demo.context.signedIn, isTrue);
    expect(demo.context.role, AccountRole.buyer);
    expect(() => demo.signIn(email: 'comprador@trato.test', password: 'yanlis-sifre'), throwsA(isA<RepoException>()));
    await demo.signOut();
    expect(demo.context.signedIn, isFalse);
  });

  test('list_products → product_detail → estimate_landed_cost sayıları tutarlı', () async {
    if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');
    final page = await buyer.listProducts(const ProductQuery(limit: 5));
    expect(page.items, hasLength(5));
    expect(page.total, greaterThanOrEqualTo(40));
    final next = await buyer.listProducts(const ProductQuery(limit: 5, offset: 5));
    expect(next.items.map((p) => p.id).toSet().intersection(page.items.map((p) => p.id).toSet()), isEmpty);

    final row = page.items.firstWhere((p) => p.landedUnitUsd != null);
    final detail = await buyer.product(row.slug, destPort: 'VELAG');
    expect(detail.id, row.id);
    expect(detail.landed, isNotNull);
    expect(detail.landed!.perUnitUsd, closeTo(row.landedUnitUsd!, 0.0001), reason: 'liste = MOQ dökümü');

    final k = await buyer.estimateLandedCost(productId: detail.id, qty: detail.moq, destPort: 'VELAG');
    expect(k.totalUsd, closeTo(detail.landed!.totalUsd, 0.001));
    final sum = k.goodsUsd + (k.freightUsd ?? 0) + k.insuranceUsd + k.dutyUsd + k.customsFeeUsd + k.ivaUsd;
    expect(sum, closeTo(k.totalUsd, 0.011), reason: 'döküm toplamı tutar');
    expect(k.perUnitUsd, closeTo(k.totalUsd / k.qty, 0.0001));
    if (k.perUnitUsdLow != null) expect(k.perUnitUsdLow, lessThanOrEqualTo(k.perUnitUsd));

    final cards = await buyer.productCards([detail.id], destPort: 'VELAG');
    expect(cards.single.id, detail.id);
  });

  test(
    'konuşma başlat → mesaj (aynı client_id iki kez → tek satır) → tedarikçiye Realtime ile düşer → yanıt',
    () async {
      if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');
      conversationId = await buyer.startConversation(supplier.context.account!.companyId);
      expect(await buyer.startConversation(supplier.context.account!.companyId), conversationId);

      final supplierSees = supplier.watchMessages(conversationId).asBroadcastStream();
      final firstList = await supplierSees.first; // abonelik açıldı
      expect(firstList, isEmpty);

      final clientId = uuidV4();
      final msg = OutgoingMessage(
        conversationId: conversationId,
        clientId: clientId,
        body: 'Hola, ¿tienen stock? ($_run)',
        lang: 'es',
        createdAt: DateTime.now(),
      );
      await buyer.send(msg);
      await buyer.outbox.flush();
      expect(buyer.outbox.pending, isEmpty);
      // Aynı client_id ikinci kez: arka uç aynı satırı döndürür.
      await buyer.send(msg);
      await buyer.outbox.flush();

      final got = await _until(supplierSees, (l) => l.any((m) => m.clientId == clientId));
      expect(got.where((m) => m.clientId == clientId), hasLength(1));
      expect(got.firstWhere((m) => m.clientId == clientId).mine, isFalse);

      final convs = await _until(
        supplier.watchConversations(),
        (l) => l.any((c) => c.id == conversationId && c.unread > 0),
      );
      expect(convs.firstWhere((c) => c.id == conversationId).counterpart.name, contains('Comprador IT'));

      final buyerSees = buyer.watchMessages(conversationId).asBroadcastStream();
      await buyerSees.first;
      final reply = uuidV4();
      await supplier.send(
        OutgoingMessage(
          conversationId: conversationId,
          clientId: reply,
          body: 'Merhaba, stokta var.',
          lang: 'tr',
          createdAt: DateTime.now(),
        ),
      );
      await supplier.outbox.flush();
      final back = await _until(buyerSees, (l) => l.any((m) => m.clientId == reply));
      expect(back.firstWhere((m) => m.clientId == reply).lang, 'tr');

      await buyer.markRead(conversationId);
      final read = await _until(
        buyer.watchConversations(),
        (l) => l.any((c) => c.id == conversationId && c.unread == 0),
      );
      expect(read, isNotEmpty);
    },
  );

  test('çeviri ucu yoksa / 503 → translation_unavailable (orijinal gösterilir)', () async {
    if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');
    final list = await buyer.watchMessages(conversationId).first;
    await expectLater(
      buyer.requestTranslation(list.first.id),
      throwsA(isA<RepoException>().having((e) => e.code, 'code', 'translation_unavailable')),
    );
  });

  test('çıkış kutusu: ağ yokken kuyrukta bekler, ağ gelince aynı client_id ile gider', () async {
    if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');
    final stream = buyer.watchMessages(conversationId).asBroadcastStream();
    await stream.first;
    await buyer.debugSetNetwork(up: false);
    final clientId = uuidV4();
    await buyer.send(
      OutgoingMessage(
        conversationId: conversationId,
        clientId: clientId,
        body: 'Mensaje sin conexión ($_run)',
        lang: 'es',
        createdAt: DateTime.now(),
      ),
    );
    await buyer.outbox.flush();
    expect(buyer.outbox.pending.map((m) => m.clientId), contains(clientId));
    expect(buyer.isOnline, isFalse);

    await buyer.debugSetNetwork(up: true); // bağlantı gelince kuyruk boşalır
    final got = await _until(
      stream,
      (l) => l.any((m) => m.clientId == clientId && m.delivery == Delivery.sent && !m.id.startsWith('local-')),
    );
    expect(got.where((m) => m.clientId == clientId), hasLength(1));
    expect(buyer.outbox.pending, isEmpty);
  });

  test('talep panosu: önce önbellek, sonra ağ (son güncelleme)', () async {
    if (!_up) return markTestSkipped(_enabled ? 'yerel Supabase kapalı' : '--dart-define=INTEGRATION=true verilmedi');
    // Herkese açık panoya test talebi yazılmaz (web e2e aynı veritabanında).
    final net = await buyer.watchRfqBoard().firstWhere((f) => !f.fromCache);
    expect(net.value, isNotEmpty);
    final cached = await buyer.watchRfqBoard().first;
    expect(cached.fromCache, isTrue, reason: 'ikinci açılış önbellekten başlar');
    expect(cached.value.length, net.value.length);
  });
}
