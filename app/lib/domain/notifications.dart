/// Uygulama içi bildirimler (`notifications` tablosu).
///
/// `payload` anahtarları backend.md "Dalga 4 — Bildirim yükleri" tablosundadır.
/// Dalga 4 öncesi satırlarda alanlar eksik olabilir; hiçbir okuma yükteki bir
/// alanın varlığına güvenmez (eksikse metin ve rota yedeğe düşer).
library;

import 'package:flutter/foundation.dart';

import '../core/time.dart';
import 'models.dart';

enum NotificationKind {
  quoteReceived('quote_received'),
  rfqQuote('rfq_quote'),
  quoteAccepted('quote_accepted'),
  quoteDeclined('quote_declined'),
  orderStatus('order_status'),
  paymentReported('payment_reported'),
  paymentConfirmed('payment_confirmed'),
  verificationResult('verification_result'),

  /// Bu sürümün tanımadığı tür (ileride eklenen bildirimler).
  unknown('');

  const NotificationKind(this.wire);
  final String wire;

  static NotificationKind parse(String? s) =>
      values.firstWhere((k) => k.wire == s && k != unknown, orElse: () => unknown);
}

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.rawKind,
    required this.payload,
    required this.createdAt,
    this.readAt,
  });

  factory AppNotification.fromJson(Json j) {
    final raw = j['kind'] as String? ?? '';
    final p = j['payload'];
    return AppNotification(
      id: j['id'] as String,
      kind: NotificationKind.parse(raw),
      rawKind: raw,
      payload: p is Map ? p.cast<String, dynamic>() : const {},
      readAt: parseTimestampOrNull(j['read_at']),
      createdAt: parseTimestamp(j['created_at'] as String),
    );
  }

  final String id;
  final NotificationKind kind;
  final String rawKind;
  final Json payload;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  AppNotification markedRead(DateTime at) => AppNotification(
    id: id,
    kind: kind,
    rawKind: rawKind,
    payload: payload,
    createdAt: createdAt,
    readAt: readAt ?? at,
  );

  // ── Yük okuyucuları: eksik/yanlış tipte alan null döner ──

  String? str(String key) {
    final v = payload[key];
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  double? number(String key) {
    final v = payload[key];
    return switch (v) {
      final num n => n.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };
  }

  /// Sipariş numarası: yeni anahtar `order_number`, eski `number`.
  String? get orderNumber => str('order_number') ?? str('number');

  /// Karşı şirket adı (tedarikçi bildirimlerinde alıcı, alıcıda tedarikçi).
  String? get counterparty => str('counterparty_name') ?? str('supplier_name');
}

/// Bildirimin açacağı rota. Yükte kimlik yoksa bir üst listeye düşer; hedefi
/// olmayan tür (bilinmeyen) null döner (yalnız okundu işaretlenir).
///
/// [companyProfilePath]: doğrulama sonucu bildirimi için şirket profili rotası;
/// tedarikçi şirket profili ekranı hazır değilse null geçilir ve hesap sayfasına düşer.
String? notificationRoute(AppNotification n, {String? companyProfilePath}) {
  final conv = n.str('conversation_id');
  final order = n.str('order_id');
  switch (n.kind) {
    case NotificationKind.quoteReceived:
    case NotificationKind.rfqQuote:
    case NotificationKind.quoteDeclined:
      return conv != null ? '/mensajes/$conv' : '/mensajes';
    case NotificationKind.quoteAccepted:
      if (order != null) return '/pedidos/$order';
      return conv != null ? '/mensajes/$conv' : '/pedidos';
    case NotificationKind.orderStatus:
    case NotificationKind.paymentReported:
    case NotificationKind.paymentConfirmed:
      if (order != null) return '/pedidos/$order';
      return conv != null ? '/mensajes/$conv' : '/pedidos';
    case NotificationKind.verificationResult:
      return companyProfilePath ?? '/cuenta';
    case NotificationKind.unknown:
      return null;
  }
}
