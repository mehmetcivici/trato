import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/state/providers.dart';

import '../helpers.dart';

/// Favori yazımını ve sunucu akışını testin denetlediği sabit veri arka ucu.
class _GatedBackend extends FixtureBackend {
  _GatedBackend({super.auth}) : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());

  final server = StreamController<Set<String>>.broadcast();
  Completer<void>? gate;
  Object? failWith;
  final writes = <(String, bool)>[];

  @override
  Stream<Set<String>> watchFavoriteIds() => server.stream;

  @override
  Future<void> setFavorite(String productId, bool on) async {
    writes.add((productId, on));
    final g = gate;
    if (g != null) await g.future;
    final e = failWith;
    if (e != null) throw e;
  }
}

Future<ProviderContainer> _container(FixtureBackend backend) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      clockProvider.overrideWithValue(testClock),
      backendProvider.overrideWithValue(backend),
    ],
  );
  addTearDown(c.dispose);
  c.listen(favoritesProvider, (_, _) {});
  await c.read(contextProvider.future);
  await pumpEventQueue();
  return c;
}

void main() {
  test('sabit veri: alıcının kayıtlı favorileri gelir, ekle/kaldır kalıcı', () async {
    final backend = FixtureBackend(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
    final c = await _container(backend);
    expect(c.read(favoritesProvider), {'p-termo-1l', 'p-termo-500'});

    await c.read(favoritesProvider.notifier).toggle('p-termo-1l');
    await pumpEventQueue();
    expect(c.read(favoritesProvider), {'p-termo-500'});
    expect((await backend.favoriteProducts(destPort: 'VELAG')).map((p) => p.id), ['p-termo-500']);

    await c.read(favoritesProvider.notifier).toggle('p-termo-1l');
    await pumpEventQueue();
    expect(c.read(favoritesProvider), {'p-termo-1l', 'p-termo-500'});
    // En son eklenen önce.
    expect((await backend.favoriteProducts(destPort: 'VELAG')).first.id, 'p-termo-1l');
  });

  test('oturum yoksa boş küme; tedarikçide boş liste', () async {
    final anon = await _container(FixtureBackend(clock: testClock, latency: Duration.zero, auth: AuthStart.anonymous));
    expect(anon.read(favoritesProvider), isEmpty);
    final supplierBackend = FixtureBackend(clock: testClock, latency: Duration.zero, auth: AuthStart.supplier);
    final sup = await _container(supplierBackend);
    expect(sup.read(favoritesProvider), isEmpty);
    expect(await supplierBackend.favoriteProducts(destPort: 'VELAG'), isEmpty);
  });

  test('iyimser güncelleme: anında görünür, hata olunca geri alınır ve hata yükselir', () async {
    final backend = _GatedBackend();
    final c = await _container(backend);
    backend.server.add({'a'});
    await pumpEventQueue();
    expect(c.read(favoritesProvider), {'a'});

    backend
      ..gate = Completer<void>()
      ..failWith = const RepoException('offline');
    final f = c.read(favoritesProvider.notifier).toggle('b');
    expect(c.read(favoritesProvider), {'a', 'b'}, reason: 'iyimser');
    backend.gate!.complete();
    await expectLater(f, throwsA(isA<RepoException>()));
    expect(c.read(favoritesProvider), {'a'}, reason: 'geri alındı');

    // Kaldırma da geri alınır.
    backend.gate = null;
    await expectLater(c.read(favoritesProvider.notifier).toggle('a'), throwsA(isA<RepoException>()));
    expect(c.read(favoritesProvider), {'a'});
    expect(backend.writes, [('b', true), ('a', false)]);
  });

  test('işlem sürerken gelen sunucu kümesi kaybolmaz (ilk yükleme dâhil)', () async {
    final backend = _GatedBackend();
    final c = await _container(backend);
    // İlk yükleme henüz gelmeden kullanıcı kaydeder.
    backend.gate = Completer<void>();
    final f = c.read(favoritesProvider.notifier).toggle('x');
    expect(c.read(favoritesProvider), {'x'});
    backend.server.add({'a', 'b'}); // işlemden önce okunmuş sunucu kümesi
    await pumpEventQueue();
    expect(c.read(favoritesProvider), {'x'}, reason: 'süren işlem ezilmez');
    backend.gate!.complete();
    await f;
    expect(c.read(favoritesProvider), {'a', 'b', 'x'});

    // Başarısız işlem sırasında gelen küme: değişiklik olmadan sunucu kümesi.
    backend
      ..gate = Completer<void>()
      ..failWith = const RepoException('timeout');
    final g = c.read(favoritesProvider.notifier).toggle('y');
    backend.server.add({'a', 'b', 'x'});
    await pumpEventQueue();
    backend.gate!.complete();
    await expectLater(g, throwsA(isA<RepoException>()));
    expect(c.read(favoritesProvider), {'a', 'b', 'x'});
  });

  test('oturum değişince önceki kullanıcının süren işlemi yeni duruma yazmaz', () async {
    final backend = _GatedBackend();
    final c = await _container(backend);
    backend.server.add({'a'});
    await pumpEventQueue();
    backend
      ..gate = Completer<void>()
      ..failWith = const RepoException('offline');
    // A'nın "kaldır" işlemi başarısız olursa geri alma 'a'yı B'nin (boş) kümesine eklememeli.
    final f = c.read(favoritesProvider.notifier).toggle('a');
    await backend.signOut();
    await pumpEventQueue();
    expect(c.read(favoritesProvider), isEmpty);
    backend.gate!.complete();
    await expectLater(f, throwsA(isA<RepoException>()));
    expect(c.read(favoritesProvider), isEmpty);
  });

  test('girişsiz kaydetme isteği girişten sonra tamamlanır', () async {
    final backend = _GatedBackend(auth: AuthStart.anonymous);
    final c = await _container(backend);
    c.read(pendingFavoriteProvider.notifier).set('p-1');
    await backend.signIn(email: 'comprador@trato.test', password: 'secreto123');
    await pumpEventQueue();
    backend.server.add(const {});
    await pumpEventQueue();
    expect(backend.writes, [('p-1', true)]);
    expect(c.read(favoritesProvider), {'p-1'});
    expect(c.read(pendingFavoriteProvider), isNull);
  });
}
