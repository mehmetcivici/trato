@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:trato/app/app.dart';
import 'package:trato/data/fixture/fixture_backend.dart';

import '../helpers.dart';

/// Tedarikçi: Ürünlerim (üç boyut; masaüstünde düzenleme bölmesi açık),
/// halka açık vitrin, şirket profili. Dosya: `goldens/app-supplier-<ekran>-<boyut>.png`.
void main() {
  Future<void> shot(WidgetTester tester, String name) =>
      expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-supplier-$name.png'));

  for (final (form, size) in [(Device.phone, 'phone'), (Device.tablet, 'tablet')]) {
    testWidgets('products · $size', (tester) async {
      await pumpApp(tester, form: form, location: '/mis-productos', auth: AuthStart.supplier);
      try {
        await shot(tester, 'products-$size');
      } finally {
        resetPlatform();
      }
    });
  }

  testWidgets('products · desktop · editor', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: '/mis-productos', auth: AuthStart.supplier);
    try {
      await tester.tap(find.text('Juego de cubiertos 24 piezas'));
      await settle(tester);
      await shot(tester, 'products-desktop');
    } finally {
      resetPlatform();
    }
  });

  for (final (form, size) in [(Device.phone, 'phone'), (Device.desktop, 'desktop')]) {
    testWidgets('storefront · $size', (tester) async {
      await pumpApp(tester, form: form, location: '/proveedores/karadeniz-metal', auth: AuthStart.anonymous);
      try {
        await shot(tester, 'storefront-$size');
      } finally {
        resetPlatform();
      }
    });
  }

  testWidgets('company · phone', (tester) async {
    await pumpApp(tester, form: Device.phone, location: '/cuenta/empresa', auth: AuthStart.supplier);
    try {
      await shot(tester, 'company-phone');
    } finally {
      resetPlatform();
    }
  });
}
