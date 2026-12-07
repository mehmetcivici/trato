import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';

import '../helpers.dart';

const _termo = 'Termo de acero inoxidable 1 L, doble pared';

void main() {
  testWidgets('teklif formu: boş gönderim hata; ürün seçimi kademe fiyatı + canlı toplam; gönder → sohbette kart', (
    tester,
  ) async {
    await pumpApp(tester, form: Device.phone, location: '/mensajes/c-karadeniz/cotizar', auth: AuthStart.supplier);
    try {
      expect(find.text('Nueva cotización'), findsOneWidget);
      await tester.tap(find.text('Enviar cotización'));
      await settle(tester);
      expect(find.text('Agregue al menos una línea.'), findsOneWidget);

      // Ürün seç: açıklama, MOQ (500), kademe fiyatı 4,10 → $2.050,00.
      await tester.tap(find.text('Línea libre'));
      await settle(tester);
      await tester.tap(find.text(_termo).last);
      await settle(tester);
      expect(find.text(r'$2.050,00'), findsWidgets);

      // 1.200 adet → kademe 3,85 → $4.620,00; 50 koli × 0,085 = 4,25 m³.
      final qty = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Cant. 1');
      await tester.enterText(find.descendant(of: qty, matching: find.byType(TextField)), '1200');
      await settle(tester);
      expect(find.text(r'$4.620,00'), findsWidgets);
      expect(find.textContaining('4,3 m³'), findsOneWidget);

      await tester.tap(find.text('Enviar cotización'));
      await settle(tester);
      expect(find.text('Cotización enviada.'), findsOneWidget);
      expect(find.text('Nueva cotización'), findsNothing);
      await tester.ensureVisible(find.text('Retirar cotización').last);
      expect(find.text('Retirar cotización'), findsWidgets);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('teklif formu: CFR seçilince navlun zorunlu', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: '/mensajes/c-karadeniz/cotizar', auth: AuthStart.supplier);
    try {
      await tester.tap(find.text('Línea libre').first);
      await settle(tester);
      await tester.tap(find.text(_termo).last);
      await settle(tester);
      await tester.tap(find.text('CFR'));
      await settle(tester);
      expect(find.text('Flete marítimo USD'), findsOneWidget);
      await tester.tap(find.text('Enviar cotización').last);
      await settle(tester);
      expect(find.text('Indique el flete para CFR/CIF.'), findsWidgets);
    } finally {
      resetPlatform();
    }
  });
}
