import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/domain/catalog_admin.dart';
import 'package:trato/ui/basics.dart';

import '../helpers.dart';

/// Arka uçtaki güncel ürün. `runAsync` zorunlu: `Stream.first` aboneliği iptal
/// eder ve sabit verinin iptal geleceği kök bölgede (`Future._nullFuture`)
/// tamamlanır; FakeAsync bölgesinde doğrudan beklenirse test gövdesi gerçek
/// mikro görev kuyruğunda sürer ve sonraki ilk `tap`/`pump` sonsuza dek bekler.
Future<MyProduct> _product(WidgetTester tester, TestApp app, String id) async {
  final all = await tester.runAsync(() => FixtureCatalogAdmin.of(app.backend).watchMyProducts().first);
  return all!.firstWhere((p) => p.id == id);
}

void main() {
  testWidgets('masaüstü: koşul formu doğrular, kaydeder; seçim değişince kaydedilmemiş uyarısı', (tester) async {
    final app = await pumpApp(tester, form: Device.desktop, location: '/mis-productos', auth: AuthStart.supplier);
    try {
      await tester.tap(find.text('Juego de cubiertos 24 piezas'));
      await settle(tester);
      expect(find.text('Guardar precios'), findsOneWidget);

      // MOQ'yu ilk kademeden farklı yap + 2. kademenin fiyatını ilkinden yüksek yap → hatalar.
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(1), '400'); // MOQ (0: arama)
      await tester.enterText(fields.at(6), '9,90'); // 2. kademe fiyatı (1 MOQ, 2 süre, 3–4 kademe 1)
      await settle(tester);
      await tester.tap(find.text('Guardar precios'));
      await settle(tester);
      expect(find.text('El primer tramo debe empezar en el pedido mínimo'), findsOneWidget);
      expect(find.text('El precio debe ser menor que el del tramo anterior'), findsOneWidget);
      expect((await _product(tester, app, 'p-cubiertos-24')).moq, 500, reason: 'geçersiz form kaydedilmez');

      // Başka satıra geçmek kaydedilmemiş değişiklik uyarısı verir.
      await tester.tap(find.text('Olla a presión 6 L, acero inoxidable'));
      await settle(tester);
      expect(find.text('¿Descartar los cambios?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await settle(tester);

      await tester.enterText(fields.at(1), '500');
      await tester.enterText(fields.at(6), '7,20');
      await settle(tester);
      await tester.tap(find.text('Guardar precios'));
      await settle(tester);
      final p = await _product(tester, app, 'p-cubiertos-24');
      expect(p.tiers.map((t) => t.unitPriceUsd), [7.8, 7.2, 6.6]);
      expect(find.text('Guardado'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('telefon: hızlı durum değişimi (duraklatılmış → yayında) ve çevrimdışı hata', (tester) async {
    final app = await pumpApp(tester, form: Device.phone, location: '/mis-productos', auth: AuthStart.supplier);
    try {
      await tester.scrollUntilVisible(
        find.text('Juego de cubiertos 24 piezas'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await settle(tester);
      // Kartın kendisi (TCard); en yakın Column yalnız başlık+MOQ satırını kapsar, durum düğmesini değil.
      final card = find.ancestor(of: find.text('Juego de cubiertos 24 piezas'), matching: find.byType(TCard)).first;
      await tester.tap(find.descendant(of: card, matching: find.text('Pausado')).first);
      await settle(tester);
      await tester.tap(find.text('Publicado').last);
      await settle(tester);
      expect(find.text('Producto publicado: ya aparece en el mercado.'), findsOneWidget);
      expect((await _product(tester, app, 'p-cubiertos-24')).status, ProductStatus.active);

      // Fiyatsız taslak yayınlanamaz (no_price), çevrimdışıyken net hata.
      await app.backend.setOnline(false);
      await tester.scrollUntilVisible(
        find.text('Granit döküm tava 28 cm'),
        -200,
        scrollable: find.byType(Scrollable).last,
      );
      await settle(tester);
      final pan = find.ancestor(of: find.text('Granit döküm tava 28 cm'), matching: find.byType(TCard)).first;
      await tester.tap(find.descendant(of: pan, matching: find.text('Borrador')).first);
      await settle(tester);
      await tester.tap(find.text('Publicado').last);
      await settle(tester);
      expect(find.textContaining('conexión'), findsWidgets);
      expect((await _product(tester, app, 'p-sarten-28')).status, ProductStatus.draft);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('vitrin: ürün sayfasındaki tedarikçi adı vitrine götürür; oturumsuz "Contactar" girişe yollar', (
    tester,
  ) async {
    await pumpApp(tester, form: Device.desktop, location: '/producto/termo-acero-inox-1l', auth: AuthStart.anonymous);
    try {
      expect(find.text('Contactar'), findsNothing);
      await tester.tap(find.text('Karadeniz Metal').first);
      await settle(tester);
      expect(find.text('Karadeniz Metal'), findsWidgets);
      expect(find.text('Contactar'), findsOneWidget);
      expect(find.textContaining('Llegó completo'), findsOneWidget);

      await tester.ensureVisible(find.text('Contactar'));
      await tester.tap(find.text('Contactar'));
      await settle(tester);
      expect(find.text('Contactar'), findsNothing, reason: 'oturumsuz → giriş ekranı');
      expect(find.text('Para escribir a proveedores, pedir cotizaciones y seguir sus pedidos.'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('şirket profili: alıcı doğrulama ister → bekleyen', (tester) async {
    await pumpApp(tester, form: Device.phone, location: '/cuenta/empresa', auth: AuthStart.buyer);
    try {
      expect(find.text('No es público: solo lo ven usted y el equipo de verificación.'), findsOneWidget);
      expect(find.text('J-40123456-7'), findsOneWidget);
      await tester.ensureVisible(find.text('Solicitar verificación'));
      await tester.tap(find.text('Solicitar verificación'));
      await settle(tester);
      expect(find.textContaining('Solicitud enviada'), findsOneWidget);
      expect(find.text('Solicitar verificación'), findsNothing);
    } finally {
      resetPlatform();
    }
  });
}
