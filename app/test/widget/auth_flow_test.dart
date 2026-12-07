import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/ui/button.dart';

import '../helpers.dart';

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(TextField),
);

void main() {
  testWidgets('oturumsuz: pazar açık; Mensajes → giriş → giriş sonrası mesajlara döner', (tester) async {
    await pumpApp(tester, form: Device.phone, auth: AuthStart.anonymous);
    try {
      expect(find.textContaining('Solicitudes recientes', findRichText: true), findsOneWidget);
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('nav-bottom')), matching: find.text('Mensajes')));
      await settle(tester);
      expect(find.text('Para escribir a proveedores, pedir cotizaciones y seguir sus pedidos.'), findsOneWidget);

      await tester.enterText(_field('Correo'), 'comprador@trato.test');
      await tester.enterText(_field('Contraseña'), 'Trato2026!');
      await tester.tap(find.widgetWithText(TButton, 'Entrar'));
      await settle(tester);
      expect(find.text('Karadeniz Metal'), findsOneWidget, reason: 'mesaj listesine dönüldü');
    } finally {
      resetPlatform();
    }
  });

  testWidgets('kayıt → kayıt tamamlama (tedarikçi) → tedarikçi kabuğu', (tester) async {
    await pumpApp(tester, form: Device.desktop, auth: AuthStart.anonymous, location: '/registro');
    try {
      await tester.tap(find.text('Proveedor — Türkiye'));
      await tester.enterText(_field('Correo'), 'nuevo@empresa.com.tr');
      await tester.enterText(_field('Contraseña'), 'secreto1');
      await tester.tap(find.widgetWithText(TButton, 'Crear cuenta'));
      await settle(tester);
      expect(find.text('Complete su registro'), findsOneWidget);

      await tester.enterText(_field('Nombre y apellido'), 'Ayşe Demir');
      await tester.enterText(_field('Nombre de la empresa'), 'Demir Tekstil');
      await tester.tap(find.text('Guardar y continuar'));
      await settle(tester);

      final sidebar = find.byKey(const ValueKey('nav-sidebar'));
      expect(find.descendant(of: sidebar, matching: find.text('Mis productos')), findsOneWidget);
      expect(find.descendant(of: sidebar, matching: find.text('Mercado')), findsNothing);
      expect(find.text('Su catálogo'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('derin bağlantı oturumsuz: /pedidos → giriş (de=/pedidos)', (tester) async {
    await pumpApp(tester, form: Device.tablet, auth: AuthStart.anonymous, location: '/pedidos');
    try {
      expect(find.text('Entrar'), findsWidgets);
      expect(find.byKey(const ValueKey('nav-rail')), findsNothing, reason: 'giriş ekranı kabuk dışında');
    } finally {
      resetPlatform();
    }
  });
}
