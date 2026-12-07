import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trato/app/app.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/state/providers.dart';

/// Testlerin "şimdi"si: 5 Ara 2026, 11:20 (sabit veri buna göre üretilir).
final DateTime testNow = DateTime(2026, 12, 5, 11, 20);

DateTime testClock() => testNow;

enum Device { phone, tablet, desktop }

extension DeviceX on Device {
  Size get size => switch (this) {
    Device.phone => const Size(390, 844),
    Device.tablet => const Size(834, 1194),
    Device.desktop => const Size(1440, 900),
  };

  double get dpr => switch (this) {
    Device.phone => 2,
    Device.tablet => 1.5,
    Device.desktop => 1.5,
  };

  /// Masaüstü fare yoğunluğu (36 dp denetimler), mobil dokunmatik (44 dp).
  TargetPlatform get platform => switch (this) {
    Device.phone => TargetPlatform.android,
    Device.tablet => TargetPlatform.iOS,
    Device.desktop => TargetPlatform.macOS,
  };
}

class TestApp {
  TestApp(this.backend);
  final FixtureBackend backend;
}

/// Uygulamayı verilen boyut, rota, tema ve dille açar. Platform geçersiz
/// kılınır; test sonunda [resetPlatform] çağrılmalıdır.
Future<TestApp> pumpApp(
  WidgetTester tester, {
  Device form = Device.phone,
  String location = '/',
  ThemeMode theme = ThemeMode.light,
  String locale = 'es',
  bool endlessAnimations = false,
  AuthStart auth = AuthStart.buyer,
}) async {
  tester.view.physicalSize = form.size * form.dpr;
  tester.view.devicePixelRatio = form.dpr;
  addTearDown(tester.view.reset);
  debugDefaultTargetPlatformOverride = form.platform;

  SharedPreferences.setMockInitialValues({'settings.theme': theme.name, 'settings.locale': locale});
  final prefs = await SharedPreferences.getInstance();
  final backend = FixtureBackend(
    clock: testClock,
    latency: Duration.zero,
    outboxStore: MemoryOutboxStore(),
    auth: auth,
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(testClock),
        backendProvider.overrideWithValue(backend),
      ],
      child: TratoApp(initialLocation: location, includeDebugRoutes: true),
    ),
  );
  if (endlessAnimations) {
    // Galeri: yükleniyor çizgisi ve düğme çarkı sonsuz döner; kare kare ilerlet.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  } else {
    await settle(tester);
  }
  return TestApp(backend);
}

/// `pumpAndSettle` + akış mikro görevleri için birkaç kare.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Pencere boyutunu test içinde değiştirir (masaüstünde pencere daraltma).
Future<void> resize(WidgetTester tester, Device form) async {
  tester.view.physicalSize = form.size * form.dpr;
  tester.view.devicePixelRatio = form.dpr;
  await settle(tester);
}

void resetPlatform() => debugDefaultTargetPlatformOverride = null;
