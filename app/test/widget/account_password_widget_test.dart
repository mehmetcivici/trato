import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trato/app/app.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/state/providers.dart';

import '../helpers.dart';

/// Şifre değişimini sayan / bekleten / düşüren sabit veri arka ucu.
class _PwBackend extends FixtureBackend {
  _PwBackend() : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore());
  final calls = <String>[];
  Completer<void>? gate;
  Object? failWith;

  @override
  Future<void> changePassword(String newPassword) async {
    calls.add(newPassword);
    final g = gate;
    if (g != null) await g.future;
    final e = failWith;
    if (e != null) throw e;
    await super.changePassword(newPassword);
  }
}

Future<_PwBackend> _open(WidgetTester tester, {Device form = Device.phone}) async {
  tester.view.physicalSize = form.size * form.dpr;
  tester.view.devicePixelRatio = form.dpr;
  addTearDown(tester.view.reset);
  debugDefaultTargetPlatformOverride = form.platform;
  SharedPreferences.setMockInitialValues({'settings.theme': 'light', 'settings.locale': 'es'});
  final prefs = await SharedPreferences.getInstance();
  final backend = _PwBackend();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(testClock),
        backendProvider.overrideWithValue(backend),
      ],
      child: const TratoApp(initialLocation: '/cuenta', includeDebugRoutes: true),
    ),
  );
  await settle(tester);
  await tester.scrollUntilVisible(
    find.text('Cambiar contraseña'),
    300,
    scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first,
  );
  await settle(tester);
  await tester.tap(find.text('Cambiar contraseña'));
  await settle(tester);
  return backend;
}

Finder _field(String label) => find.byWidgetPredicate((w) => w is EditableText).at(label == 'a' ? 0 : 1);

Future<void> _fill(WidgetTester tester, String a, String b) async {
  await tester.enterText(_field('a'), a);
  await tester.enterText(_field('b'), b);
  await tester.pump();
}

/// Formun gönder düğmesi (başlık da aynı metni taşır: sonuncusu düğme).
Finder get _submit => find.text('Cambiar contraseña').last;

void main() {
  testWidgets('mutlu yol: iki alan eşleşir → Auth çağrılır, ileti çıkar, pencere kapanır', (tester) async {
    try {
      final b = await _open(tester);
      expect(find.text('Nueva contraseña'), findsOneWidget);
      await _fill(tester, 'nuevaClave123', 'nuevaClave123');
      await tester.tap(_submit);
      await settle(tester);
      expect(b.calls, ['nuevaClave123']);
      expect(find.text('Contraseña actualizada'), findsOneWidget);
      expect(find.text('Nueva contraseña'), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('doğrulama: kısa ve eşleşmeyen şifre gönderilmez', (tester) async {
    try {
      final b = await _open(tester);
      await _fill(tester, 'corta', 'corta');
      await tester.tap(_submit);
      await settle(tester);
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
      await _fill(tester, 'nuevaClave123', 'otraCosa999');
      await tester.tap(_submit);
      await settle(tester);
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
      expect(b.calls, isEmpty);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('hata: aynı şifre kendi iletisiyle gösterilir, form açık kalır; yazınca ileti kalkar', (tester) async {
    try {
      final b = await _open(tester);
      b.failWith = const RepoException('same_password');
      await _fill(tester, 'nuevaClave123', 'nuevaClave123');
      await tester.tap(_submit);
      await settle(tester);
      expect(find.text('La nueva contraseña debe ser distinta de la actual.'), findsOneWidget);
      expect(find.text('Contraseña actualizada'), findsNothing);
      expect(find.text('Nueva contraseña'), findsOneWidget);
      await tester.enterText(_field('a'), 'nuevaClave1234');
      await tester.pump();
      expect(find.text('La nueva contraseña debe ser distinta de la actual.'), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('hata: çevrimdışı iletisi', (tester) async {
    try {
      final b = await _open(tester);
      b.failWith = const RepoException('offline');
      await _fill(tester, 'nuevaClave123', 'nuevaClave123');
      await tester.tap(_submit);
      await settle(tester);
      expect(find.text('Sin conexión. Se reintentará al reconectar.'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('gönderim sürerken Enter ikinci istek göndermez', (tester) async {
    try {
      final b = await _open(tester);
      b.gate = Completer<void>();
      await _fill(tester, 'nuevaClave123', 'nuevaClave123');
      await tester.tap(_submit);
      await tester.pump();
      await tester.showKeyboard(_field('b'));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(b.calls, hasLength(1));
      b.gate!.complete();
      await settle(tester);
      expect(b.calls, hasLength(1));
      expect(find.text('Contraseña actualizada'), findsOneWidget);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('masaüstü: iletişim kutusunda form, taşma yok', (tester) async {
    try {
      final b = await _open(tester, form: Device.desktop);
      expect(find.text('Repita la contraseña'), findsOneWidget);
      await _fill(tester, 'nuevaClave123', 'nuevaClave123');
      await tester.tap(_submit);
      await settle(tester);
      expect(b.calls, ['nuevaClave123']);
      expect(tester.takeException(), isNull);
    } finally {
      resetPlatform();
    }
  });
}
