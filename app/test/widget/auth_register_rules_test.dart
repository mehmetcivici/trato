import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/ui/field.dart';

import '../helpers.dart';

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(TField)).first,
  matching: find.byType(TextField),
);

void main() {
  testWidgets('kayıt: şifre en az 8 karakter (şifre değiştirmeyle aynı)', (tester) async {
    await pumpApp(tester, form: Device.desktop, auth: AuthStart.anonymous, location: '/registro');
    try {
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
      await tester.enterText(_field('Correo'), 'nuevo@empresa.com.tr');
      await tester.enterText(_field('Contraseña'), 'secre12');
      await tester.tap(find.text('Crear cuenta').last);
      await settle(tester);
      expect(find.textContaining('mínimo 8 caracteres'), findsOneWidget);
      expect(find.text('Complete su registro'), findsNothing);

      await tester.enterText(_field('Contraseña'), 'secre123');
      await tester.tap(find.text('Crear cuenta').last);
      await settle(tester);
      expect(find.text('Complete su registro'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });
}
