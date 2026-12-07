import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets('teklif kartı: kabul → onay penceresi → sipariş oluşur → siparişe git', (tester) async {
    await pumpApp(tester, form: Device.phone, location: '/mensajes/c-karadeniz');
    try {
      await tester.ensureVisible(find.text('Aceptar cotización'));
      await settle(tester);
      expect(find.text('Pendiente'), findsOneWidget);

      await tester.tap(find.text('Aceptar cotización'));
      await settle(tester);
      // Onay penceresi: başlık + tutar + tedarikçi.
      expect(find.text('¿Aceptar la cotización COT-0412?'), findsOneWidget);
      expect(find.textContaining(r'$6.660,00'), findsWidgets);
      expect(find.textContaining('Karadeniz Metal'), findsWidgets);

      // Penceredeki onay düğmesi (kartınki de aynı metni taşır).
      await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.text('Aceptar cotización')));
      await settle(tester);

      expect(find.text('Aceptada'), findsOneWidget);
      expect(find.text('Aceptar cotización'), findsNothing);
      expect(find.textContaining('Cotización COT-0412 aceptada · pedido creado', findRichText: true), findsOneWidget);

      await tester.ensureVisible(find.text('Ver pedido'));
      await tester.tap(find.text('Ver pedido'));
      await settle(tester);
      expect(find.text('TRT-26-000122'), findsWidgets);
      expect(find.text('El proveedor prepara la proforma.'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('teklif kartı: ret onaylanmazsa hiçbir şey değişmez', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: '/mensajes/c-karadeniz');
    try {
      await tester.ensureVisible(find.text('Rechazar'));
      await tester.tap(find.text('Rechazar'));
      await settle(tester);
      expect(find.text('¿Rechazar la cotización COT-0412?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await settle(tester);
      expect(find.text('Pendiente'), findsWidgets);
      expect(find.text('Aceptar cotización'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('sohbet: Enter gönderir; çevrimdışıyken mesaj kuyrukta görünür', (tester) async {
    final app = await pumpApp(tester, form: Device.desktop, location: '/mensajes/c-denizli');
    try {
      await app.backend.setOnline(false);
      await settle(tester);
      expect(find.text('Sin conexión · mostrando datos guardados'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Le envío el logo hoy.');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.text('Le envío el logo hoy.'), findsOneWidget);
      expect(find.text('En cola · se envía al reconectar'), findsOneWidget);
      expect(find.text('1 mensaje en cola'), findsOneWidget);

      await app.backend.setOnline(true);
      await settle(tester);
      expect(find.text('En cola · se envía al reconectar'), findsNothing);
      // Balon + konuşma listesindeki son mesaj önizlemesi.
      expect(find.text('Le envío el logo hoy.'), findsNWidgets(2));
    } finally {
      resetPlatform();
    }
  });
}
