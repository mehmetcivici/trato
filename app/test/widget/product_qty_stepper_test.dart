import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/ui/field.dart';

import '../helpers.dart';

// `TQtyStepper`'ın yerel ayara duyarlı ondalık okuması (K1). Önceden ortak
// konteyner rezervasyon ekranında sınanıyordu (7 Ara 2026'da kalktı); aynı
// bileşen indirilmiş maliyet hesaplayıcısında kullanılıyor.
//
// Porselen karo: MOQ 1.500 m², miktar m² (ondalıklı olabilir).
const _slug = '/producto/porcelanato-60x60-gris-mate';

Finder get _stepperField => find.descendant(of: find.byType(TQtyStepper), matching: find.byType(TextField)).first;

String _stepperText(WidgetTester tester) => tester.widget<TextField>(_stepperField).controller!.text;

Future<void> _blur(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await settle(tester);
}

/// Dökümdeki mal bedeli satırı miktarı gösterir ("… 2.500,5 m² × $6,20").
Finder _goods(String qty) => find.textContaining(qty, findRichText: true);

void main() {
  testWidgets('K1: odak kaybı "1.500" değerini değiştirmez; "2.500,5" → 2.500,5 (es)', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: _slug);
    try {
      expect(_stepperText(tester), '1.500');
      await tester.tap(_stepperField);
      await settle(tester);
      await _blur(tester);
      expect(_stepperText(tester), '1.500', reason: 'binlik ayırıcı ondalık sanılmaz (1,5 → MOQ değil)');

      // Ondalıklı giriş: "2.500,5" → 2.500,5 (25.005 değil).
      await tester.enterText(_stepperField, '2.500,5');
      await _blur(tester);
      expect(_stepperText(tester), '2.500,5');
      expect(_goods('2.500,5 m²'), findsWidgets);

      // Ondalık işareti silinmez: "1.600,0" → 1.600 (16.000 değil).
      await tester.enterText(_stepperField, '1.600,0');
      await _blur(tester);
      expect(_stepperText(tester), '1.600');

      // Belirsiz giriş (es'te "1.5") sayıya dönüşmez; önceki değer kalır.
      await tester.enterText(_stepperField, '1.5');
      await _blur(tester);
      expect(_stepperText(tester), '1.600');
    } finally {
      resetPlatform();
    }
  });

  testWidgets('K1: en dilinde "2,500.5" → 2,500.5', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: _slug, locale: 'en');
    try {
      expect(_stepperText(tester), '1,500');
      await tester.enterText(_stepperField, '2,500.5');
      await _blur(tester);
      expect(_stepperText(tester), '2,500.5');
      expect(_goods('2,500.5 m²'), findsWidgets);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('K1: MOQ altı giriş MOQ\'ya çekilir (es "2,5" → 1.500, 25 değil)', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: _slug);
    try {
      await tester.enterText(_stepperField, '2.000');
      await _blur(tester);
      expect(_stepperText(tester), '2.000');
      await tester.enterText(_stepperField, '2,5');
      await _blur(tester);
      expect(_stepperText(tester), '1.500');
    } finally {
      resetPlatform();
    }
  });
}
