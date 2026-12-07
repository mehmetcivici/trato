import 'package:flutter/material.dart';

import '../../data/repositories.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../theme/theme.dart';
import '../basics.dart';
import '../button.dart';
import '../dialog.dart';
import '../icons.dart';

/// İmza öge 4 — Teklif kartı: sohbet içinde proforma gibi duran kalem tablosu.
/// Kabul düğmesi kartın içindedir; kabulde sipariş oluşur (RPC `respond_quote`).
class QuoteCard extends StatefulWidget {
  const QuoteCard({
    super.key,
    required this.quote,
    required this.supplierName,
    required this.portNames,
    this.canRespond = false,
    this.onRespond,
    this.onViewOrder,
    this.onWithdraw,
  });

  final Quote quote;
  final String supplierName;
  final Map<String, String> portNames;

  /// Alıcı ve teklif `sent` durumundaysa true.
  final bool canRespond;

  /// Kabulde sipariş id döner.
  final Future<String?> Function(bool accept)? onRespond;
  final void Function(String orderId)? onViewOrder;

  /// Tedarikçi kendi `sent` teklifini geri çekebilir (RPC `withdraw_quote`).
  final Future<void> Function()? onWithdraw;

  @override
  State<QuoteCard> createState() => _QuoteCardState();
}

class _QuoteCardState extends State<QuoteCard> {
  bool? _busy; // true: kabul ediliyor, false: reddediliyor
  String? _error;

  Future<void> _respond(bool accept) async {
    final l = context.l;
    final f = context.fmt;
    final q = widget.quote;
    final ok = await confirmDialog(
      context,
      title: accept ? l.quoteAcceptTitle(q.number) : l.quoteDeclineTitle(q.number),
      body: accept ? l.quoteAcceptBody(f.usd(q.totalUsd), widget.supplierName) : l.quoteDeclineBody,
      confirmLabel: accept ? l.quoteAccept : l.quoteDecline,
      danger: !accept,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = accept;
      _error = null;
    });
    try {
      await widget.onRespond?.call(accept);
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _withdraw() async {
    final l = context.l;
    final q = widget.quote;
    final ok = await confirmDialog(
      context,
      title: l.quoteFlowWithdrawTitle(q.number),
      body: l.quoteFlowWithdrawBody,
      confirmLabel: l.quoteFlowWithdraw,
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = false;
      _error = null;
    });
    try {
      await widget.onWithdraw?.call();
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final q = widget.quote;
    final cfr = q.incoterm == Incoterm.cfr || q.incoterm == Incoterm.cif;
    final origin = cfr && q.destPort != null
        ? (widget.portNames[q.destPort] ?? q.destPort!)
        : (widget.portNames[q.originPort] ?? q.originPort);
    final tone = switch (q.status) {
      QuoteStatus.sent => Tone.tag,
      QuoteStatus.accepted => Tone.ok,
      QuoteStatus.declined || QuoteStatus.withdrawn || QuoteStatus.expired => Tone.neutral,
    };
    String usd2(double v) => '\$${f.number(v, decimals: 2)}';

    return Container(
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: Shape.r4,
        border: Border.all(color: q.status == QuoteStatus.sent ? c.lineStrong : c.line),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth < 380;
          const pad = EdgeInsets.symmetric(horizontal: 14);

          Widget header() => Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.quoteTitle(q.number), style: t.subheading.copyWith(color: c.ink)),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.supplierName} · ${f.date(q.createdAt)}',
                        style: t.small.copyWith(color: c.ink2, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                StatusLabel(l.quoteStatus(q.status.wire), tone: tone, filled: true),
              ],
            ),
          );

          Widget itemsWide() {
            final h = t.small.copyWith(color: c.ink3);
            return Padding(
              padding: pad,
              child: Table(
                columnWidths: const {
                  0: FlexColumnWidth(),
                  1: IntrinsicColumnWidth(),
                  2: IntrinsicColumnWidth(),
                  3: IntrinsicColumnWidth(),
                },
                defaultVerticalAlignment: TableCellVerticalAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  TableRow(
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: c.line)),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(l.colDescription, style: h),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 12, bottom: 5),
                        child: Text(l.colQty, style: h, textAlign: TextAlign.right),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 12, bottom: 5),
                        child: Text(l.colUnitPrice, style: h, textAlign: TextAlign.right),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 12, bottom: 5),
                        child: Text(l.colAmount, style: h, textAlign: TextAlign.right),
                      ),
                    ],
                  ),
                  for (final it in q.items)
                    TableRow(
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: c.line)),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Text(it.description, style: t.data.copyWith(color: c.ink)),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: Text(
                            l.qtyUnit(f, it.qty, it.unit),
                            style: t.data.copyWith(color: c.ink),
                            textAlign: TextAlign.right,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: Text(
                            f.usd(it.unitPriceUsd),
                            style: t.data.copyWith(color: c.ink),
                            textAlign: TextAlign.right,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: Text(
                            usd2(it.lineTotalUsd),
                            style: t.data.copyWith(color: c.ink),
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            );
          }

          Widget itemsNarrow() => Padding(
            padding: pad,
            child: Column(
              children: [
                for (final it in q.items)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: c.line)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(it.description, style: t.data.copyWith(color: c.ink)),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${l.qtyUnit(f, it.qty, it.unit)} × ${f.usd(it.unitPriceUsd)}',
                                style: t.small.copyWith(color: c.ink2, fontSize: 12),
                              ),
                            ),
                            Text(usd2(it.lineTotalUsd), style: t.data.copyWith(color: c.ink)),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );

          Widget term(String k, String v) => Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: narrow ? 92 : 110,
                  child: Text(k, style: t.small.copyWith(color: c.ink3, fontSize: 12)),
                ),
                Expanded(
                  child: Text(v, style: t.data.copyWith(color: c.ink)),
                ),
              ],
            ),
          );

          final orderId = q.orderId;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              header(),
              narrow ? itemsNarrow() : itemsWide(),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Container(
                  padding: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: c.ink)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(l.quoteTotal(q.incoterm.wire, origin), style: t.dataStrong.copyWith(color: c.ink)),
                      ),
                      Text(usd2(q.totalUsd), style: t.price.copyWith(color: c.ink, fontSize: 16)),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: Column(
                  children: [
                    if (q.freightUsd > 0) term(l.quoteFlowFreight, usd2(q.freightUsd)),
                    term(l.quoteLead, l.days(q.leadTimeDays)),
                    term(l.quoteVolume, f.cbm(q.totalCbm)),
                    term(l.quoteValid, f.date(q.validUntil)),
                    if (q.paymentTerms.isNotEmpty) term(l.quotePayment, q.paymentTerms),
                    if (q.notes.isNotEmpty) term(l.quoteNotes, q.notes),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                  child: Text(_error!, style: t.small.copyWith(color: c.signal, fontSize: 12)),
                ),
              if (widget.canRespond && q.status == QuoteStatus.sent)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Row(
                    children: [
                      TButton(
                        label: l.quoteDecline,
                        kind: TButtonKind.secondary,
                        loading: _busy == false,
                        onPressed: _busy == null ? () => _respond(false) : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TButton(
                          label: l.quoteAccept,
                          icon: AppIcons.check,
                          expand: true,
                          loading: _busy == true,
                          onPressed: _busy == null ? () => _respond(true) : null,
                        ),
                      ),
                    ],
                  ),
                )
              else if (widget.onWithdraw != null && q.status == QuoteStatus.sent)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TButton(
                      label: l.quoteFlowWithdraw,
                      kind: TButtonKind.danger,
                      loading: _busy == false,
                      onPressed: _busy == null ? _withdraw : null,
                    ),
                  ),
                )
              else if (q.status == QuoteStatus.accepted && orderId != null && widget.onViewOrder != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TButton(
                      label: l.viewOrder,
                      kind: TButtonKind.ghost,
                      trailingIcon: AppIcons.chevron,
                      onPressed: () => widget.onViewOrder!(orderId),
                    ),
                  ),
                )
              else
                const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }
}
