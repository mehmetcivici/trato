import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trato/app/app.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/state/providers.dart';
import 'package:trato/ui/signature/product_card.dart';

import '../helpers.dart';

/// Favori ürün listesi istenirse hata veren sabit veri arka ucu.
class _FlakyFavorites extends FixtureBackend {
  _FlakyFavorites() : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
  Object? failList;

  @override
  Future<List<ProductListItem>> favoriteProducts({required String destPort}) async {
    final e = failList;
    if (e != null) throw e;
    return super.favoriteProducts(destPort: destPort);
  }
}

Future<void> _pump(WidgetTester tester, FixtureBackend backend, {Device form = Device.phone}) async {
  tester.view.physicalSize = form.size * form.dpr;
  tester.view.devicePixelRatio = form.dpr;
  addTearDown(tester.view.reset);
  debugDefaultTargetPlatformOverride = form.platform;
  SharedPreferences.setMockInitialValues({'settings.theme': 'light', 'settings.locale': 'es'});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(testClock),
        backendProvider.overrideWithValue(backend),
      ],
      child: const TratoApp(initialLocation: '/cuenta/favoritos', includeDebugRoutes: true),
    ),
  );
  await settle(tester);
}

void main() {
  testWidgets('mutlu yol: kayıtlı ürünler kart olarak; kaldırınca kart ve sayı güncellenir; hepsi gidince boş durum', (
    tester,
  ) async {
    try {
      await pumpApp(tester, location: '/cuenta/favoritos');
      expect(find.text('Favoritos'), findsWidgets);
      expect(find.text('2 productos guardados'), findsOneWidget);
      expect(find.byType(ProductCard), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('fav-p-termo-1l')));
      await settle(tester);
      expect(find.byType(ProductCard), findsOneWidget);
      expect(find.text('1 producto guardado'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('fav-p-termo-500')));
      await settle(tester);
      expect(find.byType(ProductCard), findsNothing);
      expect(find.text('Aún no tiene favoritos'), findsOneWidget);
      await tester.tap(find.text('Ir al mercado'));
      await settle(tester);
      expect(find.text('Aún no tiene favoritos'), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('hata: kaldırma başarısızsa kart geri gelir ve ileti çıkar (iyimser geri alma)', (tester) async {
    try {
      final app = await pumpApp(tester, location: '/cuenta/favoritos');
      await app.backend.setOnline(false);
      await tester.tap(find.byKey(const ValueKey('fav-p-termo-1l')));
      await settle(tester);
      expect(find.byType(ProductCard), findsNWidgets(2));
      expect(find.textContaining('No se pudo actualizar sus favoritos.'), findsOneWidget);
      expect(find.text('2 productos guardados'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('liste yüklenemezse hata durumu ve yeniden dene', (tester) async {
    try {
      final backend = _FlakyFavorites()..failList = const RepoException('offline');
      await _pump(tester, backend);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(ProductCard), findsNothing);
      backend.failList = null;
      await tester.tap(find.text('Reintentar'));
      await settle(tester);
      expect(find.byType(ProductCard), findsNWidgets(2));
    } finally {
      resetPlatform();
    }
  });

  testWidgets('geniş masaüstü: kartlar en az 196 dp (sütun sayısı içerik genişliğinden)', (tester) async {
    try {
      await pumpApp(tester, form: Device.desktop, location: '/cuenta/favoritos');
      // Geniş pencere: ızgara 1180 dp'de durur, sütun sayısı ona göre hesaplanmalı.
      tester.view.physicalSize = const Size(2200, 1200) * Device.desktop.dpr;
      await settle(tester);
      final cards = find.byType(ProductCard);
      expect(cards, findsNWidgets(2));
      for (final e in cards.evaluate()) {
        expect(tester.getSize(find.byWidget(e.widget)).width, greaterThanOrEqualTo(196));
      }
      expect(tester.takeException(), isNull);
    } finally {
      resetPlatform();
    }
  });
}
