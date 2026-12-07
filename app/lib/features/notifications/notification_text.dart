import 'package:flutter/widgets.dart';

import '../../core/format.dart';
import '../../domain/notifications.dart';
import '../../l10n/l10n.dart';
import '../../ui/icons.dart';

/// Bildirimin gösterilecek metni (başlık + isteğe bağlı gövde).
@immutable
class NotificationText {
  const NotificationText(this.title, this.body);
  final String title;
  final String? body;
}

/// Türe göre somut metin. Yükteki alanlar eksikse (Dalga 4 öncesi satırlar)
/// metin yedeğe düşer; hiçbir koşulda boş başlık, `null` ya da `{…}` çıkmaz.
NotificationText notificationText(L10n l, Fmt f, AppNotification n) {
  String? usd(String key) {
    final v = n.number(key);
    return v == null ? null : f.usd(v);
  }

  final total = usd('total_usd');
  final order = n.orderNumber;
  final who = n.counterparty;
  final rfq = n.str('rfq_title');
  final status = n.str('status');
  final parts = <String>[];

  String title;
  switch (n.kind) {
    case NotificationKind.quoteReceived:
      title = l.notifQuoteReceivedTitle(who ?? l.notifSupplierWord);
      parts
        ..addAll([?total])
        ..addAll([if (rfq != null) l.notifRfqRef(rfq)]);
    case NotificationKind.rfqQuote:
      title = l.notifRfqQuoteTitle(who ?? l.notifSupplierWord);
      parts
        ..addAll([?total])
        ..addAll([if (rfq != null) l.notifRfqRef(rfq)]);
    case NotificationKind.quoteAccepted:
      title = l.notifQuoteAcceptedTitle(who ?? l.notifBuyerWord);
      parts
        ..addAll([if (order != null) l.notifOrderRef(order)])
        ..addAll([?total]);
    case NotificationKind.quoteDeclined:
      title = l.notifQuoteDeclinedTitle(who ?? l.notifBuyerWord);
      parts
        ..addAll([?total])
        ..addAll([if (rfq != null) l.notifRfqRef(rfq)]);
    case NotificationKind.orderStatus:
      title = order != null
          ? (status != null ? l.notifOrderStatusTitle(order, l.orderStatus(status)) : l.notifOrderUpdated(order))
          : (status != null ? l.notifOrderStatusNoNumber(l.orderStatus(status)) : l.notifOrderUpdatedPlain);
      parts
        ..addAll([?who])
        ..addAll([?total]);
    case NotificationKind.paymentReported:
      final amount = usd('amount_usd');
      title = amount != null ? l.notifPaymentReported(amount) : l.notifPaymentReportedPlain;
      final method = n.str('method');
      parts
        ..addAll([if (order != null) l.notifOrderRef(order)])
        ..addAll([if (method != null) l.paymentMethod(method)])
        ..addAll([?who]);
    case NotificationKind.paymentConfirmed:
      final amount = usd('amount_usd');
      title = amount != null ? l.notifPaymentConfirmed(amount) : l.notifPaymentConfirmedPlain;
      parts
        ..addAll([if (order != null) l.notifOrderRef(order)])
        ..addAll([?who]);
    case NotificationKind.verificationResult:
      title = switch (status) {
        'verified' => l.notifVerificationVerified,
        'rejected' => l.notifVerificationRejected,
        'pending' => l.notifVerificationPending,
        _ => l.notifVerificationOther,
      };
      final note = n.str('note');
      final company = n.str('company_name');
      parts.addAll([if (note != null) l.notifNote(note) else ?company]);
    case NotificationKind.unknown:
      title = l.notifUnknownTitle;
  }
  return NotificationText(title, parts.isEmpty ? null : parts.join(' · '));
}

IconData notificationIcon(NotificationKind kind) => switch (kind) {
  NotificationKind.quoteReceived || NotificationKind.rfqQuote => AppIcons.rfqs,
  NotificationKind.quoteAccepted => AppIcons.check,
  NotificationKind.quoteDeclined => AppIcons.close,
  NotificationKind.orderStatus => AppIcons.orders,
  NotificationKind.paymentReported || NotificationKind.paymentConfirmed => AppIcons.payment,
  NotificationKind.verificationResult => AppIcons.verified,
  NotificationKind.unknown => AppIcons.bell,
};
