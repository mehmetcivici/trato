import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../theme/theme.dart';
import '../basics.dart';
import '../icons.dart';
import '../pressable.dart';

/// Talep satırı: başlık, miktar, hedef fiyat, varış limanı, eyalet, teklif
/// sayısı, yaş. Alıcı kimliği gösterilmez (`rfq_board`).
class RfqRow extends StatelessWidget {
  const RfqRow({
    super.key,
    required this.rfq,
    required this.now,
    required this.onTap,
    this.selected = false,
    this.dense = false,
  });

  final RfqItem rfq;
  final DateTime now;
  final VoidCallback onTap;
  final bool selected;

  /// Pazar ekranındaki kısa liste.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final r = rfq;
    final title = r.titleIn(context.lang);

    final facts = <String>[
      l.qtyUnit(f, r.qty, r.unit),
      if (r.targetPriceUsd != null) l.rfqTarget(f.usd(r.targetPriceUsd!)),
      '→ ${r.destPort}',
      if (!dense && r.neededBy != null) l.rfqNeededBy(f.dateShort(r.neededBy!)),
    ];

    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: title,
      builder: (context, s) => Container(
        padding: EdgeInsets.symmetric(horizontal: dense ? 12 : 16, vertical: dense ? 10 : 12),
        decoration: BoxDecoration(
          color: selected ? c.seaWash : (s.hovered ? c.hover : c.paper),
          border: Border(
            bottom: BorderSide(color: c.line),
            left: BorderSide(color: selected ? c.sea : Colors.transparent, width: 2),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: dense ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.subheading.copyWith(color: c.ink, fontSize: 13.5),
                        ),
                      ),
                      if (r.mine)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: StatusLabel(l.rfqMine, tone: Tone.sea, filled: true),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    facts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.data.copyWith(color: c.ink),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          [r.buyerRegion, l.ago(r.createdAt, now)].whereType<String>().join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.small.copyWith(color: c.ink2, fontSize: 12),
                        ),
                      ),
                      if (r.buyerVerified) ...[
                        const SizedBox(width: 4),
                        Tooltip(
                          message: l.rfqVerifiedBuyer,
                          child: Icon(AppIcons.verified, size: 13, color: c.seaText),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${r.quoteCount}',
                  style: t.price.copyWith(fontSize: 16, color: r.quoteCount == 0 ? c.ink3 : c.ink),
                ),
                Text(l.rfqQuotesLabel(r.quoteCount), style: t.small.copyWith(color: c.ink3)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
