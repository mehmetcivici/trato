import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/state/providers.dart';
import 'package:trato/ui/field.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

const _slug = 'termo-acero-inox-1l';
const _contact = 'Contactar al proveedor';

/// Sunucu gibi davranır: çevrimdışıyken konuşma açılamaz.
class _OfflineFixture extends FixtureBackend {
  _OfflineFixture()
    : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore(), auth: AuthStart.buyer);

  @override
  Future<String> startConversation(String supplierCompanyId) async => throw const RepoException('offline');
}

void main() {
  testWidgets('Y5: oturumsuz "Contactar" giriş sayfasına götürür (sessiz hata yok)', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: '/producto/$_slug', auth: AuthStart.anonymous);
    try {
      await tester.tap(find.text(_contact).first);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Entrar'), findsWidgets);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('Y5: çevrimdışı hata kullanıcıya gösterilir', (tester) async {
    await pumpWithOverrides(
      tester,
      [messagingRepositoryProvider.overrideWithValue(_OfflineFixture())],
      form: Device.desktop,
      location: '/producto/$_slug',
    );
    try {
      await tester.tap(find.text(_contact).first);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('Y5: çift dokunuş tek ürün mesajı', (tester) async {
    final app = await pumpWithOverrides(
      tester,
      const [],
      form: Device.desktop,
      location: '/producto/$_slug',
      latency: const Duration(milliseconds: 40),
    );
    try {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await settle(tester);
      await tester.tap(find.text(_contact).first);
      await tester.pump(const Duration(milliseconds: 5));
      await tester.tap(find.text(_contact).first, warnIfMissed: false);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      final p = await tester.runAsync(() => app.backend.product(_slug, destPort: 'VELAG'));
      final conv = await tester.runAsync(() => app.backend.startConversation(p!.supplier.id));
      final msgs = await tester.runAsync(() => app.backend.watchMessages(conv!).first);
      expect(msgs!.where((m) => m.kind == MessageKind.product && m.productId == p!.id), hasLength(1));
    } finally {
      resetPlatform();
    }
  });

  testWidgets('navlun dökümü karma: "1 × 40HC completo + 34,1 m³ LCL"', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: '/producto/porcelanato-60x60-gris-mate');
    try {
      final field = find.descendant(of: find.byType(TQtyStepper), matching: find.byType(TextField));
      await tester.enterText(field.first, '6.000');
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
      expect(find.textContaining('1 × 40HC completo + 34,1 m³ LCL', findRichText: true), findsWidgets);
    } finally {
      resetPlatform();
    }
  });
}
