import '../../domain/models.dart';

/// Sabit veri kipinde bildirimler: `notifications` satırı biçiminde (JSON),
/// yükler backend.md "Dalga 4" tablosuyla aynı. Sonuncu satır "eski" bir
/// bildirimdir (Dalga 4 öncesi: yük boş) — metin ve rota bozulmamalı.
List<Json> fixtureNotifications(DateTime now, {required bool supplier}) {
  String ago(Duration d) => now.subtract(d).toUtc().toIso8601String();
  var n = 0;
  Json row(String kind, Duration age, Json payload, {bool read = false}) => {
    'id': 'n-${supplier ? 's' : 'b'}-${++n}',
    'kind': kind,
    'payload': payload,
    'read_at': read ? ago(age - const Duration(minutes: 1)) : null,
    'created_at': ago(age),
  };

  if (supplier) {
    return [
      row('quote_accepted', const Duration(minutes: 9), {
        'quote_id': 'q-karadeniz-1',
        'conversation_id': 'c-karadeniz',
        'buyer_company_id': 'co-buyer',
        'total_usd': 8420,
        'order_id': 'o-121',
        'order_number': 'TRT-26-000121',
        'status': 'confirmed',
        'counterparty_name': 'Comercial Altamira, C.A.',
      }),
      row('payment_reported', const Duration(hours: 3), {
        'payment_id': 'pay-1',
        'order_id': 'o-118',
        'order_number': 'TRT-26-000118',
        'amount_usd': 3000,
        'method': 'zelle',
        'conversation_id': 'c-karadeniz',
        'counterparty_name': 'Comercial Altamira, C.A.',
      }),
      row('quote_declined', const Duration(days: 1, hours: 2), {
        'quote_id': 'q-karadeniz-2',
        'conversation_id': 'c-karadeniz',
        'total_usd': 1960,
        'counterparty_name': 'Distribuidora Lara',
      }, read: true),
      row('order_status', const Duration(days: 2), {
        'order_id': 'o-112',
        'order_number': 'TRT-26-000112',
        'status': 'delivered',
        'previous_status': 'in_customs',
        'counterparty_name': 'Comercial Altamira, C.A.',
      }, read: true),
      row('verification_result', const Duration(days: 4), {
        'company_id': 'co-karadeniz',
        'company_name': 'Karadeniz Metal',
        'status': 'verified',
        'note': null,
      }, read: true),
    ];
  }

  return [
    row('quote_received', const Duration(minutes: 12), {
      'quote_id': 'q-karadeniz-1',
      'conversation_id': 'c-karadeniz',
      'supplier_name': 'Karadeniz Metal',
      'total_usd': 8420,
      'counterparty_name': 'Karadeniz Metal',
    }),
    row('order_status', const Duration(hours: 2), {
      'order_id': 'o-118',
      'order_number': 'TRT-26-000118',
      'status': 'in_production',
      'previous_status': 'payment_confirmed',
      'counterparty_name': 'Çanak Seramik',
    }),
    row('payment_confirmed', const Duration(days: 1, hours: 1), {
      'payment_id': 'pay-2',
      'order_id': 'o-118',
      'order_number': 'TRT-26-000118',
      'amount_usd': 3000,
      'conversation_id': 'c-canak',
      'counterparty_name': 'Çanak Seramik',
    }),
    row('order_status', const Duration(days: 2), {
      'order_id': 'o-121',
      'order_number': 'TRT-26-000121',
      'status': 'shipped',
      'previous_status': 'ready_to_ship',
      'counterparty_name': 'Karadeniz Metal',
    }, read: true),
    row('rfq_quote', const Duration(days: 3), {
      'quote_id': 'q-ova-1',
      'conversation_id': 'c-ova',
      'supplier_name': 'Ova Gıda',
      'total_usd': 5200,
      'rfq_title': 'Pasta corta penne 500 g',
      'counterparty_name': 'Ova Gıda',
    }, read: true),
    row('verification_result', const Duration(days: 5), {
      'company_id': 'co-buyer',
      'company_name': 'Comercial Altamira, C.A.',
      'status': 'verified',
    }, read: true),
    row('quote_received', const Duration(days: 6), const <String, dynamic>{}, read: true),
  ];
}
