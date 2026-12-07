import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

final _bottom = find.byKey(const ValueKey('nav-bottom'));
final _rail = find.byKey(const ValueKey('nav-rail'));
final _sidebar = find.byKey(const ValueKey('nav-sidebar'));

Finder _inNav(Finder nav, String label) => find.descendant(of: nav, matching: find.text(label));

void main() {
  testWidgets('telefon (<600): alt gezinme; liste → sohbet yığını, sohbette alt çubuk gizli', (tester) async {
    await pumpApp(tester, form: Device.phone);
    try {
      expect(_bottom, findsOneWidget);
      expect(_rail, findsNothing);
      expect(_sidebar, findsNothing);
      expect(find.textContaining('Solicitudes recientes', findRichText: true), findsOneWidget);

      await tester.tap(_inNav(_bottom, 'Mensajes'));
      await settle(tester);
      expect(find.text('Karadeniz Metal'), findsOneWidget);

      await tester.tap(find.text('Karadeniz Metal'));
      await settle(tester);
      expect(find.text('Cotización COT-0412'), findsOneWidget);
      expect(_bottom, findsNothing, reason: 'sohbette yazma alanı altta; alt çubuk gizlenir');

      await tester.tap(find.byTooltip('Volver'));
      await settle(tester);
      expect(_bottom, findsOneWidget);
      expect(find.text('Ova Gıda'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('tablet (600–1100): gezinme rayı; mesajlarda liste + sohbet yan yana', (tester) async {
    await pumpApp(tester, form: Device.tablet);
    try {
      expect(_rail, findsOneWidget);
      expect(_bottom, findsNothing);
      expect(_sidebar, findsNothing);

      await tester.tap(_inNav(_rail, 'Mensajes'));
      await settle(tester);
      await tester.tap(find.text('Karadeniz Metal'));
      await settle(tester);
      // Liste (Ova Gıda satırı) ve sohbet (teklif kartı) aynı anda.
      expect(find.text('Ova Gıda'), findsOneWidget);
      expect(find.text('Cotización COT-0412'), findsOneWidget);
      // Bağlam bölmesi orta genişlikte açık değil.
      expect(find.text('Cotizaciones'), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('masaüstü (≥1100): yan menü; mesajlarda üç bölme; Esc bölmeyi kapatır', (tester) async {
    await pumpApp(tester, form: Device.desktop);
    try {
      expect(_sidebar, findsOneWidget);
      expect(_rail, findsNothing);
      expect(_bottom, findsNothing);
      // Pazarın sol süzgeç sütunu.
      expect(find.text('Categorías'), findsOneWidget);

      await tester.tap(_inNav(_sidebar, 'Mensajes'));
      await settle(tester);
      // Seçim yokken boş bölme yerine bekleyen işler.
      expect(find.text('Pendiente de su respuesta'), findsOneWidget);

      await tester.tap(find.text('Karadeniz Metal').first);
      await settle(tester);
      expect(find.text('Cotización COT-0412'), findsOneWidget);
      expect(find.text('Cotizaciones'), findsOneWidget, reason: 'bağlam bölmesi');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.text('Cotizaciones'), findsNothing);
      expect(find.text('Cotización COT-0412'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('pencere daraltılınca düzen anında değişir; dal durumu korunur', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: '/pedidos');
    try {
      expect(_sidebar, findsOneWidget);
      await resize(tester, Device.tablet);
      expect(_rail, findsOneWidget);
      expect(_sidebar, findsNothing);
      await resize(tester, Device.phone);
      expect(_bottom, findsOneWidget);
      // Aynı dal (Pedidos) açık kalır.
      expect(find.text('TRT-26-000118'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('⌘K arama alanına odaklanır (başka daldayken pazara döner)', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: '/solicitudes');
    try {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await settle(tester);
      final field = tester.widget<EditableText>(find.byType(EditableText).first);
      expect(field.focusNode.hasFocus, isTrue);
      expect(find.text('Categorías'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('derin bağlantı: /producto/:slug doğrudan açılır', (tester) async {
    await pumpApp(tester, form: Device.phone, location: '/producto/termo-acero-inox-1l');
    try {
      expect(find.text('Termo de acero inoxidable 1 L, doble pared'), findsWidgets);
      expect(find.text('Costo puesto en Venezuela'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });
}
