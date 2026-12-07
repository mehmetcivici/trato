import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/features/orders/doc_picker.dart';
import 'package:trato/ui/button.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

const _slow = Duration(seconds: 2);

void main() {
  testWidgets('D6: sipariş eylemi sürerken eylem düğmeleri meşgul (ikinci dokunuş yok)', (tester) async {
    await pumpWithOverrides(
      tester,
      const [],
      form: Device.desktop,
      location: '/pedidos/o-130',
      auth: AuthStart.supplier,
      latency: _slow,
    );
    try {
      for (var i = 0; i < 6; i++) {
        await tester.pump(_slow);
      }
      await settle(tester);
      const key = ValueKey('order-action-confirmPayment');
      await tester.tap(find.byKey(key));
      await settle(tester);
      await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.text('Confirmar pago')));
      // Diyalog kapandı, istek sürüyor: düğme meşgul olmalı.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final b = tester.widget<TButton>(find.byKey(key));
      expect(b.loading || b.onPressed == null, isTrue, reason: 'istek sürerken düğme yeniden tetiklenebilir');
      for (var i = 0; i < 4; i++) {
        await tester.pump(_slow);
      }
      await settle(tester);
      expect(find.text('Pago confirmado'), findsWidgets);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('D4: dosya seçici açıkken sayfa kapanırsa dispose sonrası setState yok', (tester) async {
    final picked = Completer<(Uint8List, String)?>();
    DocPicker.override = () => picked.future;
    await pumpApp(tester, form: Device.phone, location: '/pedidos/o-121');
    try {
      await tester.tap(find.byKey(const ValueKey('order-action-reportPayment')));
      await settle(tester);
      await tester.tap(find.text('Elegir archivo'));
      await tester.pump();
      // Seçici açıkken sayfayı kapat.
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await settle(tester);
      picked.complete((Uint8List.fromList('%PDF-1.4 test'.codeUnits), 'comprobante.pdf'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    } finally {
      DocPicker.override = null;
      resetPlatform();
    }
  });

  testWidgets('ödeme: bakiyenin %10 fazlası → tutar alanında hata, gönderilmez', (tester) async {
    await pumpApp(tester, form: Device.phone, location: '/pedidos/o-121');
    try {
      await tester.tap(find.byKey(const ValueKey('order-action-reportPayment')));
      await settle(tester);
      final sheet = find.byType(BottomSheet);
      final fields = find.descendant(of: sheet, matching: find.byType(TextField));
      await tester.enterText(fields.at(0), '999.999');
      await tester.enterText(fields.at(1), 'ZL-1');
      await tester.tap(find.descendant(of: sheet, matching: find.text('Reportar pago')).last);
      await settle(tester);
      expect(find.text('El monto supera el saldo pendiente en más de 10 %.'), findsOneWidget);
      expect(sheet, findsOneWidget);
    } finally {
      resetPlatform();
    }
  });
}
