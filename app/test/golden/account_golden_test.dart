@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:trato/app/app.dart';

import '../helpers.dart';

void main() {
  testWidgets('notificaciones · phone', (tester) async {
    await pumpApp(tester, form: Device.phone, location: '/notificaciones');
    try {
      await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-notifications-phone.png'));
    } finally {
      resetPlatform();
    }
  });

  testWidgets('notificaciones · desktop panel', (tester) async {
    await pumpApp(tester, form: Device.desktop);
    try {
      await tester.tap(find.byTooltip('Notificaciones, 3 sin leer'));
      await settle(tester);
      await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-notifications-desktop.png'));
    } finally {
      resetPlatform();
    }
  });

  for (final form in Device.values) {
    testWidgets('cuenta · ${form.name}', (tester) async {
      await pumpApp(tester, form: form, location: '/cuenta');
      try {
        await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-account-${form.name}.png'));
      } finally {
        resetPlatform();
      }
    });
  }
}
