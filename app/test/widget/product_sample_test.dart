import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/domain/models.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

const _withSample = '/producto/termo-acero-inox-1l';
const _noSample = '/producto/aceite-girasol-5l';
const _button = 'Solicitar muestra';
const _draftStart = 'Quisiera solicitar una muestra de ';

Finder get _composer => find.byWidgetPredicate((w) => w is TextField && w.maxLines == 6);

void main() {
  testWidgets('muestra: numunesi olan üründe düğme görünür', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: _withSample);
    try {
      expect(find.text(_button), findsWidgets);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('muestra: numunesiz üründe düğme yok', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: _noSample);
    try {
      expect(find.text('Contactar al proveedor'), findsWidgets);
      expect(find.text(_button), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('muestra: tedarikçi bakışında düğme yok', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: _withSample, auth: AuthStart.supplier);
    try {
      expect(find.text(_button), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('muestra: telefonda düğme görünür, taşma yok, dokunma hedefi >= 44', (tester) async {
    await pumpApp(tester, form: Device.phone, location: _withSample);
    try {
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.text(_button).first).height, greaterThan(0));
      final box = find.ancestor(of: find.text(_button).first, matching: find.byType(Container)).first;
      expect(tester.getSize(box).height, greaterThanOrEqualTo(44));
    } finally {
      resetPlatform();
    }
  });

  testWidgets('muestra: sohbet açılır, taslak yazı alanında, ürün iliştirilmiş, mesaj gönderilmemiş', (tester) async {
    final app = await pumpWithOverrides(
      tester,
      const [],
      form: Device.desktop,
      location: _withSample,
      latency: const Duration(milliseconds: 40),
    );
    try {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await settle(tester);
      await tester.tap(find.text(_button).first);
      // Gönderim kuyruğu gerçek asenkron: sahte saat tek başına ilerletmez.
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(tester.takeException(), isNull);
      expect(GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri.path, '/mensajes/c-karadeniz');
      final field = tester.widget<TextField>(_composer);
      final draft = field.controller!.text;
      expect(draft, startsWith(_draftStart));
      expect(draft, contains('Termo'));
      expect(draft, endsWith('¿Cuál es el costo de la muestra y del envío a Venezuela, y en cuánto tiempo llegaría?'));

      final p = await tester.runAsync(() => app.backend.product('termo-acero-inox-1l', destPort: 'VELAG'));
      final conv = await tester.runAsync(() => app.backend.startConversation(p!.supplier.id));
      final msgs = await tester.runAsync(() => app.backend.watchMessages(conv!).first);
      expect(msgs!.where((m) => m.kind == MessageKind.product && m.productId == p!.id), hasLength(1));
      expect(msgs.any((m) => m.body.startsWith(_draftStart)), isFalse, reason: 'taslak otomatik gönderilmemeli');
    } finally {
      resetPlatform();
    }
  });

  testWidgets('muestra: oturumsuz kullanıcı girişe yönlenir', (tester) async {
    await pumpApp(tester, form: Device.desktop, location: _withSample, auth: AuthStart.anonymous);
    try {
      await tester.tap(find.text(_button).first);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Entrar'), findsWidgets);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('muestra: çift dokunuş tek ürün mesajı', (tester) async {
    final app = await pumpWithOverrides(
      tester,
      const [],
      form: Device.desktop,
      location: _withSample,
      latency: const Duration(milliseconds: 40),
    );
    try {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await settle(tester);
      await tester.tap(find.text(_button).first);
      await tester.pump(const Duration(milliseconds: 5));
      await tester.tap(find.text(_button).first, warnIfMissed: false);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      final p = await tester.runAsync(() => app.backend.product('termo-acero-inox-1l', destPort: 'VELAG'));
      final conv = await tester.runAsync(() => app.backend.startConversation(p!.supplier.id));
      final msgs = await tester.runAsync(() => app.backend.watchMessages(conv!).first);
      expect(msgs!.where((m) => m.kind == MessageKind.product && m.productId == p!.id), hasLength(1));
    } finally {
      resetPlatform();
    }
  });
}
