@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/app/app.dart';
import 'package:trato/data/fixture/fixture_backend.dart';

import '../helpers.dart';

/// Teklif formu ve sipariş detayı (alıcı / tedarikçi bakışı).
/// Üretmek: `flutter test --update-goldens test/golden/orders_golden_test.dart`
void main() {
  for (final form in [Device.phone, Device.desktop]) {
    final name = form == Device.phone ? 'phone' : 'desktop';
    testWidgets('teklif formu · $name', (tester) async {
      await pumpApp(tester, form: form, location: '/mensajes/c-karadeniz/cotizar', auth: AuthStart.supplier);
      try {
        await tester.tap(find.text('Línea libre').first);
        await settle(tester);
        await tester.tap(find.text('Termo de acero inoxidable 1 L, doble pared').last);
        await settle(tester);
        final qty = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Cant. 1');
        await tester.enterText(find.descendant(of: qty, matching: find.byType(TextField)), '1200');
        FocusManager.instance.primaryFocus?.unfocus();
        await settle(tester);
        await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-quote-form-$name.png'));
      } finally {
        resetPlatform();
      }
    });
  }

  const orders = <String, (String, AuthStart, Device)>{
    'app-order-buyer-desktop': ('/pedidos/o-121', AuthStart.buyer, Device.desktop),
    'app-order-buyer-phone': ('/pedidos/o-121', AuthStart.buyer, Device.phone),
    'app-order-supplier-desktop': ('/pedidos/o-130', AuthStart.supplier, Device.desktop),
    'app-order-supplier-tablet': ('/pedidos/o-130', AuthStart.supplier, Device.tablet),
  };
  for (final e in orders.entries) {
    testWidgets(e.key, (tester) async {
      await pumpApp(tester, form: e.value.$3, location: e.value.$1, auth: e.value.$2);
      try {
        await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/${e.key}.png'));
      } finally {
        resetPlatform();
      }
    });
  }
}
