// İnceleme D11: favori kimlik akışı hata verirse ekran "boş" değil hata + tekrar dene gösterir.
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/state/providers.dart';
import 'package:trato/ui/states.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

/// Kimlik akışı ilk abonelikte hata; kartlar (list_products) sağlıklı.
class _FlakyIds extends FixtureBackend {
  _FlakyIds()
    : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore(), auth: AuthStart.buyer);
  bool healthy = false;

  @override
  Stream<Set<String>> watchFavoriteIds() =>
      healthy ? super.watchFavoriteIds() : Stream.error(const RepoException('offline'));
}

void main() {
  testWidgets('D11: favori akışı hatası yutulmaz; Reintentar yeniden kurar', (tester) async {
    final flaky = _FlakyIds();
    await pumpWithOverrides(
      tester,
      [favoritesRepositoryProvider.overrideWithValue(flaky)],
      form: Device.phone,
      location: '/cuenta/favoritos',
      autoRetry: false,
    );
    try {
      expect(find.byType(ErrorState), findsOneWidget, reason: 'hata "favori yok" olarak gösterilmemeli');
      flaky.healthy = true;
      await tester.tap(find.text('Reintentar'));
      await settle(tester);
      expect(find.byType(ErrorState), findsNothing);
    } finally {
      resetPlatform();
    }
  });
}
