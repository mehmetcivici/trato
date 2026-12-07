// İnceleme D5: profil kaydı sürerken pencere kapatılırsa `onDone` alttaki rotayı kapatmamalı.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trato/app/app.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/state/providers.dart';

import '../helpers.dart';

class _GatedProfile extends FixtureBackend {
  _GatedProfile() : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
  int calls = 0;
  Completer<void>? gate;

  @override
  Future<void> updateProfile({required String fullName, String? phone, String? whatsapp}) async {
    calls++;
    final g = gate;
    if (g != null) await g.future;
    await super.updateProfile(fullName: fullName, phone: phone, whatsapp: whatsapp);
  }
}

Future<_GatedProfile> _open(WidgetTester tester) async {
  const form = Device.desktop;
  tester.view.physicalSize = form.size * form.dpr;
  tester.view.devicePixelRatio = form.dpr;
  addTearDown(tester.view.reset);
  debugDefaultTargetPlatformOverride = form.platform;
  SharedPreferences.setMockInitialValues({'settings.theme': 'light', 'settings.locale': 'es'});
  final prefs = await SharedPreferences.getInstance();
  final backend = _GatedProfile();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(testClock),
        backendProvider.overrideWithValue(backend),
      ],
      child: const TratoApp(initialLocation: '/mensajes', includeDebugRoutes: true),
    ),
  );
  await settle(tester);
  // /cuenta, /mensajes'in üstüne itilir: yanlış pop olursa /mensajes'e düşeriz.
  unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/cuenta'));
  await settle(tester);
  await tester.tap(find.text('Editar perfil'));
  await settle(tester);
  return backend;
}

/// Hesap sayfası hâlâ açık mı (düzenle düğmesi görünür).
Finder get _accountPage => find.text('Editar perfil');

void main() {
  testWidgets('D5: kayıt sürerken pencere kapatılırsa alttaki sayfa kapanmaz', (tester) async {
    final backend = await _open(tester);
    try {
      expect(_accountPage, findsWidgets);
      backend.gate = Completer<void>();
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      // Pencereyi kullanıcı kapattı (dışarı dokunma / Esc).
      Navigator.of(tester.element(find.text('Guardar'))).pop();
      await settle(tester);
      expect(find.text('Guardar'), findsNothing);
      expect(_accountPage, findsOneWidget);
      backend.gate!.complete();
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(_accountPage, findsOneWidget, reason: 'onDone alttaki rotayı (/cuenta) kapattı');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
