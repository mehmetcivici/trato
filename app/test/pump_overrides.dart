import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trato/app/app.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/state/providers.dart';

import 'helpers.dart';

/// [pumpApp] gibi, ek sağlayıcı geçersiz kılmalarıyla (hata/boş akış senaryoları).
/// [latency] > 0 → istekler sürerken ikinci dokunuş/kısayol senaryoları.
/// [uiClock]: arayüzün saati (sabit veri [testClock]'la kalır; ör. en yeni mesajı yazmak için).
Future<TestApp> pumpWithOverrides(
  WidgetTester tester,
  List<Override> overrides, {
  Device form = Device.phone,
  String location = '/',
  String locale = 'es',
  AuthStart auth = AuthStart.buyer,
  Duration latency = Duration.zero,
  DateTime Function()? uiClock,
  bool autoRetry = true,
}) async {
  tester.view.physicalSize = form.size * form.dpr;
  tester.view.devicePixelRatio = form.dpr;
  addTearDown(tester.view.reset);
  debugDefaultTargetPlatformOverride = form.platform;

  SharedPreferences.setMockInitialValues({'settings.theme': ThemeMode.light.name, 'settings.locale': locale});
  final prefs = await SharedPreferences.getInstance();
  final backend = FixtureBackend(clock: testClock, latency: latency, outboxStore: MemoryOutboxStore(), auth: auth);
  await tester.pumpWidget(
    ProviderScope(
      // Riverpod 3 hatalı sağlayıcıyı kendiliğinden yeniden dener; "Reintentar" testlerinde kapalı.
      retry: autoRetry ? null : (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(uiClock ?? testClock),
        backendProvider.overrideWithValue(backend),
        ...overrides,
      ],
      child: TratoApp(initialLocation: location, includeDebugRoutes: true),
    ),
  );
  await settle(tester);
  return TestApp(backend);
}
