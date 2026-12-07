import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:trato/core/format.dart';
import 'package:trato/data/fixture/fixture_notifications.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/domain/notifications.dart';
import 'package:trato/features/notifications/notification_text.dart';
import 'package:trato/l10n/l10n.dart';

AppNotification _n(String kind, [Json payload = const {}]) => AppNotification.fromJson({
  'id': 'x',
  'kind': kind,
  'payload': payload,
  'read_at': null,
  'created_at': '2026-12-05T10:00:00Z',
});

/// backend.md "Dalga 4" tablosundaki her tür için tam yük.
final _full = <String, Json>{
  'quote_received': {
    'quote_id': 'q1',
    'conversation_id': 'c1',
    'supplier_name': 'Karadeniz Metal',
    'total_usd': 8420,
    'rfq_title': null,
    'counterparty_name': 'Karadeniz Metal',
  },
  'rfq_quote': {
    'quote_id': 'q1',
    'conversation_id': 'c1',
    'supplier_name': 'Ova Gıda',
    'total_usd': 5200.5,
    'rfq_id': 'r1',
    'rfq_title': 'Pasta corta penne',
    'counterparty_name': 'Ova Gıda',
  },
  'quote_accepted': {
    'quote_id': 'q1',
    'conversation_id': 'c1',
    'order_id': 'o1',
    'order_number': 'TRT-26-000121',
    'total_usd': 8420,
    'counterparty_name': 'Comercial Altamira',
  },
  'quote_declined': {'quote_id': 'q1', 'conversation_id': 'c1', 'total_usd': 1960, 'counterparty_name': 'Lara'},
  'order_status': {
    'order_id': 'o1',
    'order_number': 'TRT-26-000121',
    'status': 'shipped',
    'previous_status': 'ready_to_ship',
    'conversation_id': 'c1',
    'total_usd': 8420,
    'counterparty_name': 'Karadeniz Metal',
  },
  'payment_reported': {
    'payment_id': 'p1',
    'order_id': 'o1',
    'order_number': 'TRT-26-000118',
    'amount_usd': 3000,
    'method': 'zelle',
    'counterparty_name': 'Comercial Altamira',
  },
  'payment_confirmed': {
    'payment_id': 'p1',
    'order_id': 'o1',
    'order_number': 'TRT-26-000118',
    'amount_usd': 3000,
    'counterparty_name': 'Çanak Seramik',
  },
  'verification_result': {'company_id': 'co1', 'company_name': 'Karadeniz Metal', 'status': 'verified', 'note': null},
};

void _expectClean(NotificationText t, String where) {
  expect(t.title.trim(), isNotEmpty, reason: where);
  for (final s in [t.title, t.body ?? '']) {
    expect(s, isNot(contains('{')), reason: '$where: yer tutucu kaldı: $s');
    expect(s, isNot(contains('}')), reason: where);
    expect(s, isNot(contains('null')), reason: '$where: "null" sızdı: $s');
    expect(s, isNot(contains('NaN')), reason: where);
  }
  if (t.body != null) expect(t.body!.trim(), isNotEmpty, reason: where);
}

void main() {
  final kinds = _full.keys.toList();

  for (final lang in ['es', 'tr', 'en']) {
    final l = lookupL10n(Locale(lang));
    final f = Fmt(lang);

    group('bildirim metni · $lang', () {
      for (final kind in kinds) {
        test('$kind · tam yük', () {
          final t = notificationText(l, f, _n(kind, _full[kind]!));
          _expectClean(t, '$kind/$lang');
          expect(t.body, isNotNull, reason: 'tam yükte gövde somut olmalı: $kind');
        });
        test('$kind · boş yük (eski satır)', () {
          final t = notificationText(l, f, _n(kind));
          _expectClean(t, '$kind/$lang/boş');
        });
      }

      test('bilinmeyen tür bozulmaz', () {
        final t = notificationText(l, f, _n('gelecekte_eklenen', {'x': 1}));
        _expectClean(t, 'unknown/$lang');
        expect(t.body, isNull);
      });

      test('yanlış tipte alanlar bozmaz', () {
        final t = notificationText(
          l,
          f,
          _n('payment_reported', {'amount_usd': 'abc', 'order_number': 12, 'method': 5, 'counterparty_name': ''}),
        );
        _expectClean(t, 'badtypes/$lang');
      });

      test('eksik alanların her bileşimi temiz metin üretir', () {
        for (final kind in kinds) {
          final full = _full[kind]!;
          for (final drop in full.keys) {
            final p = {...full}..remove(drop);
            _expectClean(notificationText(l, f, _n(kind, p)), '$kind −$drop/$lang');
          }
        }
      });

      test('sabit veri bildirimleri (alıcı ve tedarikçi) temiz', () {
        final now = DateTime(2026, 12, 5, 11, 20);
        for (final supplier in [false, true]) {
          for (final row in fixtureNotifications(now, supplier: supplier)) {
            _expectClean(notificationText(l, f, AppNotification.fromJson(row)), '${row['id']}/$lang');
          }
        }
      });
    });
  }

  group('somut içerik', () {
    test('es: teklif — tedarikçi adı ve tutar', () {
      final t = notificationText(
        lookupL10n(const Locale('es')),
        Fmt('es'),
        _n('quote_received', _full['quote_received']!),
      );
      expect(t.title, 'Nueva cotización de Karadeniz Metal');
      expect(t.body, r'$8.420,00');
    });
    test('tr: sipariş durumu — numara ve durum', () {
      final t = notificationText(lookupL10n(const Locale('tr')), Fmt('tr'), _n('order_status', _full['order_status']!));
      expect(t.title, startsWith('Sipariş TRT-26-000121: '));
      expect(t.body, contains('Karadeniz Metal'));
    });
    test('eski `container_closing` satırı (özellik kalktı) → bilinmeyen tür, temiz metin', () {
      final l = lookupL10n(const Locale('es'));
      final t = notificationText(
        l,
        Fmt('es'),
        _n('container_closing', {'container_code': 'IST-LAG-0128', 'days_to_cutoff': 3}),
      );
      expect(NotificationKind.parse('container_closing'), NotificationKind.unknown);
      expect(t.title, l.notifUnknownTitle);
      expect(t.body, isNull);
    });
    test('es: doğrulama reddi notu gövdeye girer', () {
      final t = notificationText(
        lookupL10n(const Locale('es')),
        Fmt('es'),
        _n('verification_result', {'status': 'rejected', 'note': 'Falta el RIF'}),
      );
      expect(t.title, 'Verificación rechazada');
      expect(t.body, 'Nota: Falta el RIF');
    });
    test('eski satır: karşı taraf adı yoksa genel kelime', () {
      final t = notificationText(lookupL10n(const Locale('es')), Fmt('es'), _n('quote_received'));
      expect(t.title, 'Nueva cotización de un proveedor');
      expect(t.body, isNull);
    });
  });

  group('rota', () {
    String? route(String kind, Json p) => notificationRoute(_n(kind, p));

    test('teklif türleri → sohbet', () {
      for (final k in ['quote_received', 'rfq_quote', 'quote_declined']) {
        expect(route(k, {'conversation_id': 'c9'}), '/mensajes/c9', reason: k);
        expect(route(k, {}), '/mensajes', reason: '$k eksik yük');
      }
    });
    test('quote_accepted → sipariş, yoksa sohbet, yoksa liste', () {
      expect(route('quote_accepted', {'order_id': 'o1', 'conversation_id': 'c1'}), '/pedidos/o1');
      expect(route('quote_accepted', {'conversation_id': 'c1'}), '/mensajes/c1');
      expect(route('quote_accepted', {}), '/pedidos');
    });
    test('sipariş/ödeme türleri → sipariş detayı', () {
      for (final k in ['order_status', 'payment_reported', 'payment_confirmed']) {
        expect(route(k, {'order_id': 'o7', 'conversation_id': 'c1'}), '/pedidos/o7', reason: k);
        expect(route(k, {'conversation_id': 'c1'}), '/mensajes/c1', reason: k);
        expect(route(k, {}), '/pedidos', reason: k);
      }
    });
    test('verification_result → şirket profili rotası verilirse o, yoksa hesap', () {
      expect(route('verification_result', {'company_id': 'x'}), '/cuenta');
      expect(notificationRoute(_n('verification_result'), companyProfilePath: '/cuenta/empresa'), '/cuenta/empresa');
    });
    test('bilinmeyen tür rota üretmez', () {
      expect(route('yeni_tur', {}), isNull);
      expect(route('container_closing', {'container_code': 'IST-LAG-0128'}), isNull, reason: 'eski satır');
    });
  });

  test('model: kind ayrıştırma ve okundu', () {
    expect(NotificationKind.parse('order_status'), NotificationKind.orderStatus);
    expect(NotificationKind.parse(''), NotificationKind.unknown);
    expect(NotificationKind.parse(null), NotificationKind.unknown);
    final n = _n('order_status');
    expect(n.isRead, isFalse);
    expect(n.markedRead(DateTime(2026)).isRead, isTrue);
    expect(
      AppNotification.fromJson({'id': 'a', 'kind': 'x', 'payload': null, 'created_at': '2026-12-05T10:00:00Z'}).payload,
      isEmpty,
    );
  });
}
