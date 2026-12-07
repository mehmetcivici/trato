// İnceleme O4/O5: başarısız mesajlar kalıcı; eşlenmemiş hatada deneme sınırı
// (sonsuz yeniden deneme ve kuyruğun kilitlenmesi yok).
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';

import '../helpers.dart';

OutgoingMessage _msg(String id) =>
    OutgoingMessage(conversationId: 'c', clientId: id, body: 'hola $id', lang: 'es', createdAt: testNow);

bool _retryable(Object e) =>
    e is RepoException && const {'offline', 'timeout', 'rate_limited', 'unknown'}.contains(e.code);
bool _connectivity(Object e) => e is RepoException && const {'offline', 'timeout', 'rate_limited'}.contains(e.code);

void main() {
  test('O4: kalıcı hatayla başarısız mesaj yeniden açılışta da "gönderilemedi" olarak durur', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final a = Outbox(
      store: PrefsOutboxStore(prefs),
      sender: (_) async => throw const RepoException('body_too_long'),
      isRetryable: _retryable,
    );
    await a.bindTo('A');
    await a.enqueue(_msg('m1'));
    await a.flush();
    expect(a.failed.map((m) => m.clientId), ['m1']);
    expect(a.pending, isEmpty);

    // Uygulama kapanıp açıldı.
    final b = Outbox(store: PrefsOutboxStore(prefs), sender: (_) async {}, isRetryable: _retryable);
    await b.bindTo('A');
    expect(b.failed.map((m) => m.clientId), ['m1']);
    expect(b.failed.single.body, 'hola m1');

    // Yeniden dene → gönderilir, kayıttan düşer.
    await b.retry('m1');
    expect(b.failed, isEmpty);
    final c = Outbox(store: PrefsOutboxStore(prefs), sender: (_) async {}, isRetryable: _retryable);
    await c.bindTo('A');
    expect(c.failed, isEmpty);
    expect(c.pending, isEmpty);

    // Çıkış (discard) başarısızları da siler.
    final d = Outbox(
      store: PrefsOutboxStore(prefs),
      sender: (_) async => throw const RepoException('body_too_long'),
      isRetryable: _retryable,
    );
    await d.bindTo('A');
    await d.enqueue(_msg('m2'));
    await d.flush();
    await d.discard('A');
    final e = Outbox(store: PrefsOutboxStore(prefs), sender: (_) async {}, isRetryable: _retryable);
    await e.bindTo('A');
    expect(e.failed, isEmpty);
  });

  test('O5: eşlenmemiş hata (unknown) sınırlı denenir, sonra başarısıza düşer; arkadaki mesajlar gider', () async {
    final sent = <String>[];
    final box = Outbox(
      store: MemoryOutboxStore(),
      sender: (m) async {
        if (m.clientId == 'bad') throw const RepoException('unknown');
        sent.add(m.clientId);
      },
      isRetryable: _retryable,
      isConnectivity: _connectivity,
    );
    await box.bindTo('A');
    await box.enqueue(_msg('bad'));
    await box.enqueue(_msg('ok'));
    for (var i = 0; i < Outbox.maxAttempts + 2; i++) {
      await box.flush();
    }
    expect(box.failed.map((m) => m.clientId), ['bad']);
    expect(sent, ['ok']);
    expect(box.pending, isEmpty);
  });

  test('bağlantı hatası (offline) sınırsız beklenir, sıra korunur', () async {
    var online = false;
    final sent = <String>[];
    final box = Outbox(
      store: MemoryOutboxStore(),
      sender: (m) async {
        if (!online) throw const RepoException('offline');
        sent.add(m.clientId);
      },
      isRetryable: _retryable,
      isConnectivity: _connectivity,
    );
    await box.bindTo('A');
    await box.enqueue(_msg('m1'));
    await box.enqueue(_msg('m2'));
    for (var i = 0; i < Outbox.maxAttempts * 3; i++) {
      await box.flush();
    }
    expect(box.failed, isEmpty);
    expect(box.pending.length, 2);
    online = true;
    await box.flush();
    expect(sent, ['m1', 'm2']);
  });
}
