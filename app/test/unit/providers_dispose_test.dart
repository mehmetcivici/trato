// ignore_for_file: deprecated_member_use
// O2: parametreli (family) sağlayıcılar ekran kapanınca bırakılmalı; aksi halde
// her arama/sohbet açık akış olarak birikir ve her '*' dokunuşunda yeniden okunur.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/state/providers.dart';

import '../helpers.dart';

void main() {
  test('family sağlayıcılar dinleyici kalmayınca bırakılır', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final backend = FixtureBackend(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(testClock),
        backendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(c.dispose);

    // Canlı akışlar: son dinleyici gidince hemen bırakılır.
    final streams = <ProviderBase<Object?>>[
      productsProvider(const ProductQuery(destPort: 'VELAG', query: 'termo')),
      messagesProvider('c-karadeniz'),
      quoteProvider('q-1'),
      conversationQuotesProvider('c-karadeniz'),
      orderProvider('o-121'),
    ];
    for (final p in streams) {
      final sub = c.listen(p, (_, _) {});
      await c.pump();
      expect(c.exists(p), isTrue);
      sub.close();
      await c.pump();
      await Future<void>.delayed(Duration.zero);
      expect(c.exists(p), isFalse, reason: '$p dinleyicisiz kaldı ama bırakılmadı');
    }
    // Tek seferlik okumalar: autoDispose (kısa süre tutulup bırakılır).
    for (final p in <ProviderBase<Object?>>[
      productProvider(('termo-acero-inox-1l', 'VELAG')),
      landedCostProvider(('p-termo-1l', 500, 'VELAG')),
      productCardProvider(('p-termo-1l', 'VELAG')),
      rfqByIdProvider('r-1'),
    ]) {
      expect(p.isAutoDispose, isTrue, reason: '$p');
    }
  });

  test('O1: oturum değişince kullanıcıya özel akışlar yeniden kurulur', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final backend = _CountingBackend();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(testClock),
        backendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(c.dispose);
    final ctx = c.listen(contextProvider, (_, _) {});
    final o = c.listen(ordersProvider, (_, _) {});
    final v = c.listen(conversationsProvider, (_, _) {});
    await c.pump();
    await Future<void>.delayed(Duration.zero);
    final before = (backend.orders, backend.conversations);

    await backend.signOut();
    await Future<void>.delayed(Duration.zero);
    await c.pump();
    await backend.signIn(email: 'otro@trato.test', password: 'secreto123');
    await Future<void>.delayed(Duration.zero);
    await c.pump();
    expect(backend.orders, greaterThan(before.$1));
    expect(backend.conversations, greaterThan(before.$2));
    ctx.close();
    o.close();
    v.close();
  });
}

/// O1: kullanıcıya özel akışlar oturum değişince yeniden kurulur (yeni anahtar).
class _CountingBackend extends FixtureBackend {
  _CountingBackend() : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
  int orders = 0;
  int conversations = 0;

  @override
  Stream<List<Order>> watchOrders() {
    orders++;
    return super.watchOrders();
  }

  @override
  Stream<List<ConversationSummary>> watchConversations() {
    conversations++;
    return super.watchConversations();
  }
}
