// İnceleme D9: panoda olmayan (kapanmış/ödüllendirilmiş) talep "bulunamadı" değil,
// kendi durumuyla açılır; teklif düğmesi gösterilmez.
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/fixture/fixture_backend.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/state/providers.dart';

import '../helpers.dart';
import '../pump_overrides.dart';

/// Sunucu gibi: `rfq_board` yalnız açık talepleri verir; r-1 ödüllendirilmiş.
class _AwardedR1 extends FixtureBackend {
  _AwardedR1()
    : super(clock: testClock, latency: Duration.zero, outboxStore: MemoryOutboxStore(), auth: AuthStart.supplier);

  @override
  Stream<Fresh<List<RfqItem>>> watchRfqBoard() => super.watchRfqBoard().map(
    (f) => Fresh([
      for (final r in f.value)
        if (r.id != 'r-1') r,
    ], fetchedAt: f.fetchedAt),
  );

  @override
  Future<RfqItem?> rfqById(String id) async {
    final r = await super.rfqById(id);
    if (r == null || id != 'r-1') return r;
    return RfqItem(
      id: r.id,
      categoryId: r.categoryId,
      title: r.title,
      details: r.details,
      lang: r.lang,
      translations: r.translations,
      qty: r.qty,
      unit: r.unit,
      targetPriceUsd: r.targetPriceUsd,
      destPort: r.destPort,
      neededBy: r.neededBy,
      status: RfqStatus.awarded,
      quoteCount: r.quoteCount,
      createdAt: r.createdAt,
      expiresAt: r.expiresAt,
      buyerRegion: r.buyerRegion,
      buyerVerified: r.buyerVerified,
    );
  }
}

void main() {
  testWidgets('D9: ödüllendirilmiş talep durumuyla açılır, "bulunamadı" yok', (tester) async {
    final b = _AwardedR1();
    await pumpWithOverrides(
      tester,
      [rfqRepositoryProvider.overrideWithValue(b)],
      form: Device.desktop,
      location: '/solicitudes/r-1',
      auth: AuthStart.supplier,
    );
    try {
      expect(find.text('No encontramos esta página.'), findsNothing);
      expect(find.text('Spaghetti 400 g para marca propia, caja de 24'), findsOneWidget);
      expect(find.text('Adjudicada'), findsOneWidget);
      expect(find.text('Cotizar'), findsNothing);
    } finally {
      resetPlatform();
    }
  });
}
