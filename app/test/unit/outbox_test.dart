import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/domain/models.dart';

import '../helpers.dart';

OutgoingMessage _msg(String clientId, String body) =>
    OutgoingMessage(conversationId: 'c-denizli', clientId: clientId, body: body, lang: 'es', createdAt: testNow);

void main() {
  test('çevrimdışı gönderilen mesaj kuyrukta kalır, bağlantı gelince gönderilir', () async {
    final backend = FixtureBackend(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
    await backend.setOnline(false);

    await backend.send(_msg('a-1', 'Hola'));
    var list = await backend.watchMessages('c-denizli').first;
    expect(list.last.body, 'Hola');
    expect(list.last.delivery, Delivery.queued);
    expect(backend.outbox.pending, hasLength(1));

    await backend.setOnline(true);
    list = await backend.watchMessages('c-denizli').first;
    expect(list.last.body, 'Hola');
    expect(list.last.delivery, Delivery.sent);
    expect(backend.outbox.pending, isEmpty);
    await backend.dispose();
  });

  test('aynı client_id iki kez gönderilse de tek mesaj olur', () async {
    final backend = FixtureBackend(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
    final before = (await backend.watchMessages('c-denizli').first).length;
    await backend.send(_msg('dup', 'Uno'));
    await backend.outbox.flush();
    await backend.send(_msg('dup', 'Uno'));
    await backend.outbox.flush();
    final after = await backend.watchMessages('c-denizli').first;
    expect(after.length, before + 1);
    await backend.dispose();
  });

  test('kuyruk sırayı korur; ilk hatada durur', () async {
    final sent = <String>[];
    var fail = true;
    final outbox = Outbox(
      store: MemoryOutboxStore(),
      sender: (m) async {
        if (fail && m.clientId == 'b') throw const RepoException('offline');
        sent.add(m.clientId);
      },
    );
    await outbox.enqueue(_msg('a', '1'));
    await outbox.enqueue(_msg('b', '2'));
    await outbox.enqueue(_msg('c', '3'));
    await outbox.flush();
    expect(sent, ['a']);
    expect(outbox.pending.map((m) => m.clientId), ['b', 'c']);
    fail = false;
    await outbox.flush();
    expect(sent, ['a', 'b', 'c']);
    await outbox.dispose();
  });

  test('teklif kabulü sipariş, olay ve sistem mesajı üretir (respond_quote taklidi)', () async {
    final backend = FixtureBackend(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
    final orderId = await backend.respondQuote('q-karadeniz-1', accept: true);
    expect(orderId, isNotNull);
    final order = await backend.watchOrder(orderId!).first;
    expect(order.status, OrderStatus.confirmed);
    expect(order.totalUsd, 6660);
    final quote = await backend.watchQuote('q-karadeniz-1').first;
    expect(quote.status, QuoteStatus.accepted);
    final msgs = await backend.watchMessages('c-karadeniz').first;
    expect(msgs.last.kind, MessageKind.system);
    expect(msgs.last.systemEvent, 'quote_accepted');
    expect(() => backend.respondQuote('q-karadeniz-1', accept: true), throwsA(isA<RepoException>()));
    await backend.dispose();
  });
}
