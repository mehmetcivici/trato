// D1: "Reintentar" türetilmiş sağlayıcıyı değil kaynağı yeniden kurmalı.
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/domain/notifications.dart';
import 'package:trato/state/providers.dart';
import 'package:trato/ui/states.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

/// İlk abonelik hata, sonrakiler gerçek veri.
class _FlakyNotifications extends FixtureBackend {
  _FlakyNotifications()
    : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore(), auth: AuthStart.buyer);
  bool healthy = false;

  @override
  Stream<List<AppNotification>> watchNotifications() =>
      healthy ? super.watchNotifications() : Stream.error(const RepoException('offline'));
}

void main() {
  testWidgets('D1: pazar — talepler bölümü hata → Reintentar kaynağı yeniden okur', (tester) async {
    var healthy = false;
    await pumpWithOverrides(
      tester,
      [
        rfqBoardProvider.overrideWith(
          (ref) => healthy
              ? Stream.value(Fresh(const <RfqItem>[], fetchedAt: testNow))
              : Stream.error(const RepoException('offline')),
        ),
      ],
      form: Device.desktop,
      autoRetry: false,
    );
    try {
      expect(find.byType(ErrorState), findsWidgets);
      healthy = true;
      await tester.tap(find.text('Reintentar').first);
      await settle(tester);
      expect(find.byType(ErrorState), findsNothing);
    } finally {
      resetPlatform();
    }
  });

  testWidgets('D1: bildirimler hata → Reintentar akışı yeniden kurar', (tester) async {
    final flaky = _FlakyNotifications();
    await pumpWithOverrides(
      tester,
      [notificationRepositoryProvider.overrideWithValue(flaky)],
      form: Device.phone,
      location: '/notificaciones',
      autoRetry: false,
    );
    try {
      expect(find.byType(ErrorState), findsOneWidget);
      flaky.healthy = true;
      await tester.tap(find.text('Reintentar'));
      await settle(tester);
      expect(find.byType(ErrorState), findsNothing);
    } finally {
      resetPlatform();
    }
  });
}
