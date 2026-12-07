import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';

import '../helpers.dart';

void main() {
  testWidgets('telefon: zil rozeti, liste, dokununca okundu + hedef rota', (tester) async {
    try {
      final app = await pumpApp(tester, form: Device.phone);
      await tester.tap(find.byTooltip('Notificaciones, 3 sin leer'));
      await settle(tester);
      expect(find.text('Nueva cotización de Karadeniz Metal'), findsOneWidget);
      expect(find.byKey(const ValueKey('unread-dot')), findsNWidgets(3));

      // Realtime: yeni bildirim canlı düşer
      app.backend.pushNotification('payment_reported', {
        'order_id': 'o-118',
        'order_number': 'TRT-26-000118',
        'amount_usd': 1200,
      });
      await settle(tester);
      expect(find.text(r'Pago reportado: $1.200,00'), findsOneWidget);
      expect(find.byKey(const ValueKey('unread-dot')), findsNWidgets(4));

      // Dokununca okundu + sipariş detayına git
      await tester.tap(find.text(r'Pago reportado: $1.200,00'));
      await settle(tester);
      expect(find.text(r'Pago reportado: $1.200,00'), findsNothing); // sipariş sayfasına gidildi (liste kapandı)
    } finally {
      resetPlatform();
    }
  });

  testWidgets('doğrulama sonucu bildirimi şirket profiline gider (tedarikçi)', (tester) async {
    try {
      final app = await pumpApp(tester, form: Device.phone, location: '/notificaciones', auth: AuthStart.supplier);
      app.backend.pushNotification('verification_result', {'status': 'verified', 'company_name': 'Karadeniz Metal'});
      await settle(tester);
      // Sabit veride aynı türden eski bir bildirim de var; canlı düşen en üstte.
      await tester.tap(find.text('Su empresa fue verificada').first);
      await settle(tester);
      expect(find.text('Su empresa fue verificada'), findsNothing, reason: 'liste kapandı');
      expect(find.text('Perfil de empresa'), findsOneWidget);
      expect(find.text('Empresa verificada: su vitrina muestra la insignia.'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('tümünü okundu yap', (tester) async {
    try {
      await pumpApp(tester, form: Device.phone, location: '/notificaciones');
      expect(find.byKey(const ValueKey('unread-dot')), findsNWidgets(3));
      await tester.tap(find.text('Marcar todas como leídas'));
      await settle(tester);
      expect(find.byKey(const ValueKey('unread-dot')), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('masaüstü: zil paneli açar, Esc kapatır', (tester) async {
    try {
      await pumpApp(tester, form: Device.desktop);
      await tester.tap(find.byTooltip('Notificaciones, 3 sin leer'));
      await settle(tester);
      expect(find.text('Marcar todas como leídas'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.text('Marcar todas como leídas'), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('hesap: dil seçimi arayüzü anında değiştirir', (tester) async {
    try {
      await pumpApp(tester, form: Device.phone, location: '/cuenta');
      expect(find.text('Preferencias'), findsOneWidget);
      await tester.tap(find.text('English'));
      await settle(tester);
      expect(find.text('Preferences'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });
}
