import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/state/providers.dart';
import 'package:trato/ui/field.dart';
import 'package:trato/ui/states.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(TField)).first,
  matching: find.byType(TextField),
);

Future<void> _openForm(WidgetTester tester, String newLabel) async {
  await tester.tap(find.text(newLabel).first);
  await settle(tester);
}

/// Canlı akıştan tek okuma: sahte zaman bölgesinin dışında (yoksa test "did not complete").
Future<Fresh<List<RfqItem>>> _board(WidgetTester tester, TestApp app) async =>
    (await tester.runAsync(() => app.backend.watchRfqBoard().first))!;

void main() {
  testWidgets('Y6: en dilinde "1,000" adet ve "2.5" hedef fiyat doğru okunur', (tester) async {
    final app = await pumpApp(tester, form: Device.desktop, location: '/solicitudes', locale: 'en');
    try {
      await _openForm(tester, 'New request');
      await tester.enterText(_field('What you need'), 'Spaghetti 400 g');
      await tester.enterText(_field('Quantity'), '1,000');
      await tester.enterText(_field('Target price USD (optional)'), '2.5');
      await tester.tap(find.text('Post request').last);
      await settle(tester);
      final mine = (await _board(tester, app)).value.firstWhere((r) => r.title == 'Spaghetti 400 g');
      expect(mine.qty, 1000);
      expect(mine.targetPriceUsd, 2.5);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('Y6: es\'te belirsiz "1.5" adet yayımlanmaz, sayı hatası gösterilir', (tester) async {
    final app = await pumpApp(tester, form: Device.desktop, location: '/solicitudes');
    try {
      final before = (await _board(tester, app)).value.length;
      await _openForm(tester, 'Nueva solicitud');
      await tester.enterText(_field('Qué necesita'), 'Spaghetti 400 g');
      await tester.enterText(_field('Cantidad'), '1.5');
      await tester.tap(find.text('Publicar solicitud').last);
      await settle(tester);
      expect(find.textContaining('Revise los números'), findsOneWidget);
      expect((await _board(tester, app)).value.length, before);

      // es: "1.000" binliktir → 1000.
      await tester.enterText(_field('Cantidad'), '1.000');
      await tester.enterText(_field('Precio objetivo USD (opcional)'), '0,58');
      await tester.tap(find.text('Publicar solicitud').last);
      await settle(tester);
      final mine = (await _board(tester, app)).value.firstWhere((r) => r.title == 'Spaghetti 400 g');
      expect(mine.qty, 1000);
      expect(mine.targetPriceUsd, 0.58);
    } finally {
      resetPlatform();
    }
  });

  for (final (name, stream) in <(String, Stream<Fresh<List<RfqItem>>> Function())>[
    ('hata', () => Stream.error(const RepoException('offline'))),
    ('boş', () => Stream.value(Fresh(const <RfqItem>[], fetchedAt: testNow))),
  ]) {
    testWidgets('O8: RFQ akışı $name → geniş ekranda sonsuz iskelet yok', (tester) async {
      await pumpWithOverrides(tester, form: Device.desktop, location: '/solicitudes', [
        rfqBoardProvider.overrideWith((ref) => stream()),
      ]);
      try {
        expect(find.byType(LoadingBlock), findsNothing);
        if (name == 'hata') {
          expect(find.byType(ErrorState), findsWidgets);
        } else {
          expect(find.byType(EmptyState), findsWidgets);
        }
      } finally {
        resetPlatform();
      }
    });
  }
}
