import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

const _termo = 'Termo de acero inoxidable 1 L, doble pared';
const _latency = Duration(milliseconds: 40);

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(_latency);
  }
  await settle(tester);
}

void main() {
  testWidgets('Y3: Cmd+Enter iki kez (gönderim sürerken) tek teklif gönderir', (tester) async {
    final app = await pumpWithOverrides(
      tester,
      const [],
      form: Device.desktop,
      location: '/mensajes/c-karadeniz/cotizar',
      auth: AuthStart.supplier,
      latency: _latency,
    );
    try {
      await _wait(tester);
      final before = (await tester.runAsync(() => app.backend.watchQuotesFor('c-karadeniz').first))!.length;
      await tester.tap(find.text('Línea libre').first);
      await _wait(tester);
      await tester.tap(find.text(_termo).last);
      await _wait(tester);

      // Odak formda olsun; ikinci kısayol ilk gönderim bitmeden gelir.
      final qty = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Cant. 1');
      await tester.tap(find.descendant(of: qty, matching: find.byType(TextField)));
      await _wait(tester);
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      }
      await _wait(tester);
      final after = (await tester.runAsync(() => app.backend.watchQuotesFor('c-karadeniz').first))!.length;
      expect(after - before, 1);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('D2: gönderim sürerken form kapatılırsa dispose sonrası ref kullanılmaz', (tester) async {
    await pumpWithOverrides(
      tester,
      const [],
      form: Device.desktop,
      location: '/mensajes/c-karadeniz/cotizar',
      auth: AuthStart.supplier,
      latency: _latency,
    );
    try {
      await _wait(tester);
      await tester.tap(find.text('Línea libre').first);
      await _wait(tester);
      await tester.tap(find.text(_termo).last);
      await _wait(tester);
      await tester.tap(find.text('Enviar cotización').last);
      await tester.pump();
      // İstek sürerken paneli kapat.
      await tester.tap(find.byTooltip('Cerrar panel'));
      await _wait(tester);
      expect(find.text('Nueva cotización'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      resetPlatform();
    }
  });
}
