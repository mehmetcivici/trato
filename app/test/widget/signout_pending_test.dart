// İnceleme D8: gönderilmemiş mesaj varken çıkış onay ister (iptal → oturum açık kalır).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/ui/dialog.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

Finder get _signOut => find.widgetWithText(Scrollable, 'Cerrar sesión');

Future<void> _tapSignOut(WidgetTester tester) async {
  final target = find.text('Cerrar sesión');
  await tester.scrollUntilVisible(
    target,
    300,
    scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first,
  );
  await settle(tester);
  await tester.tap(target);
  await settle(tester);
}

void main() {
  testWidgets('D8: bekleyen mesaj varken çıkış onay ister; iptal edilince oturum sürer', (tester) async {
    final app = await pumpWithOverrides(tester, const [], form: Device.desktop, location: '/cuenta');
    try {
      await tester.runAsync(
        () => app.backend.outbox.enqueue(
          OutgoingMessage(
            conversationId: 'c-karadeniz',
            clientId: 'pending-1',
            body: 'sin enviar',
            lang: 'es',
            createdAt: testNow,
          ),
        ),
      );
      await settle(tester);
      expect(app.backend.outbox.pending, isNotEmpty);
      await _tapSignOut(tester);
      expect(find.byType(TDialog), findsOneWidget, reason: 'bekleyen mesaj sessizce silinmemeli');
      await tester.tap(find.descendant(of: find.byType(TDialog), matching: find.text('Cancelar')));
      await settle(tester);
      expect(app.backend.outbox.pending, isNotEmpty);
      expect(_signOut, findsOneWidget, reason: 'iptalde oturum açık kalmalı');
    } finally {
      resetPlatform();
    }
  });

  testWidgets('D8: bekleyen mesaj yoksa çıkış onaysız', (tester) async {
    final app = await pumpWithOverrides(tester, const [], form: Device.desktop, location: '/cuenta');
    try {
      expect(app.backend.outbox.pending, isEmpty);
      await _tapSignOut(tester);
      expect(find.byType(TDialog), findsNothing);
      expect(_signOut, findsNothing);
    } finally {
      resetPlatform();
    }
  });
}
