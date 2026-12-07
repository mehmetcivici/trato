import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/state/providers.dart';
import 'package:trato/ui/signature/chat_bubble.dart';
import 'package:trato/ui/states.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

const _conv = '/mensajes/c-karadeniz';

Finder get _composer => find.byWidgetPredicate((w) => w is TextField && w.maxLines == 6);

/// Oturumu düşmüş gibi: gönderim reddedilir.
class _SignedOutSend extends FixtureBackend {
  _SignedOutSend()
    : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore(), auth: AuthStart.buyer);

  @override
  Future<void> send(OutgoingMessage message) async => throw const RepoException('not_authenticated');
}

void main() {
  testWidgets('O6: yeni mesaj gelince balon durumu (orijinali göster) aynı mesajda kalır', (tester) async {
    // Yazılan mesaj sabit verideki tüm mesajlardan yeni olsun (listede en altta → indeksler kayar).
    await pumpWithOverrides(
      tester,
      const [],
      form: Device.desktop,
      location: _conv,
      uiClock: () => DateTime(2026, 12, 7, 9),
    );
    try {
      final toggles = find.textContaining('Ver original');
      expect(toggles, findsWidgets);
      await tester.tap(toggles.last);
      await settle(tester);
      String toggledId() => tester
          .widget<ChatBubble>(find.ancestor(of: find.text('Ver traducción'), matching: find.byType(ChatBubble)))
          .message
          .clientId;
      final before = toggledId();

      await tester.enterText(_composer, 'Nuevo mensaje de prueba');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.text('Nuevo mensaje de prueba'), findsWidgets);
      expect(find.text('Ver traducción'), findsOneWidget);
      expect(toggledId(), before, reason: 'durum başka mesajın balonuna kaymamalı');
    } finally {
      resetPlatform();
    }
  });

  testWidgets('O10: gönderim reddedilirse yazılan metin kaybolmaz ve hata gösterilir', (tester) async {
    await pumpWithOverrides(
      tester,
      [messagingRepositoryProvider.overrideWithValue(_SignedOutSend())],
      form: Device.desktop,
      location: _conv,
    );
    try {
      await tester.enterText(_composer, 'Texto importante');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(tester.widget<TextField>(_composer).controller!.text, 'Texto importante');
      expect(find.byType(SnackBar), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('D7: konuşma listesi hata verirse sohbet "bulunamadı" değil hata + tekrar dene gösterir', (tester) async {
    await pumpWithOverrides(
      tester,
      [conversationsProvider.overrideWith((ref) => Stream.error(const RepoException('offline')))],
      form: Device.phone,
      location: _conv,
    );
    try {
      expect(find.byType(ErrorState), findsWidgets);
      expect(find.text('No encontramos esta página.'), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('O9: 600 dp eşiği geçilince detaydaki girdi korunur (sayfa tipi sabit)', (tester) async {
    // Önceden konteyner detayında sınanıyordu (özellik 7 Ara 2026'da kalktı); aynı
    // `_detailPage` kalıbı sohbet detayında da geçerli.
    await pumpApp(tester, form: Device.tablet, location: _conv);
    try {
      await tester.enterText(_composer, 'Borrador sin enviar');
      await settle(tester);
      await resize(tester, Device.phone);
      expect(find.text('Borrador sin enviar'), findsOneWidget);
      await resize(tester, Device.tablet);
      expect(find.text('Borrador sin enviar'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });
}
