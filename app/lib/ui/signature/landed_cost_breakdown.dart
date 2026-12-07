import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../theme/theme.dart';
import 'price_tag.dart';
import 'route_strip.dart';

/// `estimate_landed_cost` çıktısının dökümü: her kalem ayrı satır, toplam ve
/// birim maliyet etiketle; Bs. karşılığı ve "estimado" notu her zaman görünür.
class LandedCostBreakdown extends StatelessWidget {
  const LandedCostBreakdown({
    super.key,
    required this.cost,
    required this.unit,
    required this.originName,
    required this.destName,
    this.hsChapter,
    this.showRoute = true,
  });

  final LandedCost cost;

  /// Birim kodu (`pcs`, `m2` …).
  final String unit;
  final String originName;
  final String destName;
  final String? hsChapter;
  final bool showRoute;

  /// Sakin notlar: vergi dayanağı/aralığı/güveni ve navlunun vekil olduğu.
  List<String> _notes(BuildContext context) {
    final l = context.l;
    final f = context.fmt;
    final k = cost;
    final notes = <String>[];
    if (k.dutyBasis != null) {
      final basis = switch (k.dutyBasis) {
        'hs' => l.dutyBasisHs(k.dutyHsPrefix ?? ''),
        'chapter' => l.dutyBasisChapter(k.hsChapter ?? hsChapter ?? ''),
        _ => l.dutyBasisDefault,
      };
      final parts = [
        basis,
        if (k.dutyRangeLow != null && k.dutyRangeHigh != null && k.dutyRangeHigh != k.dutyRangeLow)
          l.dutyRange(f.number(k.dutyRangeLow!, decimals: 0), f.pct(k.dutyRangeHigh!)),
        if (k.dutyConfidence != null) l.confidenceLevel(k.dutyConfidence!),
      ];
      notes.add(parts.join(' · '));
    }
    if (!k.freightIncluded || k.freightUsd == null) {
      notes.add(l.freightMissingNote);
    } else if (k.freightConfidence == 'low') {
      notes.add(l.freightProxyNote(k.freightAsOf ?? ''));
    }
    return notes;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final k = cost;
    final unitOne = l.unitOne(unit);

    Widget row(String label, String value, {String? detail, bool strong = false, bool topRule = false}) {
      return Container(
        padding: EdgeInsets.only(top: topRule ? 8 : 5, bottom: 5),
        decoration: topRule
            ? BoxDecoration(
                border: Border(top: BorderSide(color: strong ? c.ink : c.line)),
              )
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: label,
                      style: (strong ? t.dataStrong : t.data).copyWith(color: strong ? c.ink : c.ink2),
                    ),
                    if (detail != null)
                      TextSpan(
                        text: '  $detail',
                        style: t.small.copyWith(color: c.ink3),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(value, style: (strong ? t.dataStrong.copyWith(fontSize: 14) : t.data).copyWith(color: c.ink)),
          ],
        ),
      );
    }

    final money = f.number;
    String usd(double v) => '\$${money(v, decimals: 2)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showRoute) ...[
          RouteStrip(
            originCode: k.originPort,
            originName: originName,
            destCode: k.destPort,
            destName: destName,
            days: k.transitDays,
            small: true,
          ),
          const SizedBox(height: 10),
        ],
        row(l.bdGoods, usd(k.goodsUsd), detail: l.bdGoodsDetail(l.qtyUnit(f, k.qty, unit), f.usd(k.unitPriceUsd))),
        row(
          l.bdFreight,
          k.freightUsd == null ? '—' : usd(k.freightUsd!),
          detail: k.freightUsd == null
              ? l.bdFreightMissing
              : k.isMixed
              ? l.bdFreightMixed(k.fclContainers, f.cbm(k.lclCbm!))
              : (k.isFcl
                    ? l.bdFreightFcl(k.fclContainers > 0 ? k.fclContainers : k.containers)
                    : l.bdFreightLcl(f.cbm(k.cbm))),
        ),
        // Navlun platform hizmeti değil: firmaların kendi ayarlayacağı gönderim için tahmin.
        if (k.freightUsd != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(l.bdFreightEstimate, style: t.small.copyWith(color: c.ink3, fontSize: 12)),
          ),
        row(l.bdInsurance, usd(k.insuranceUsd)),
        row(l.bdCif, usd(k.cifUsd), topRule: true),
        row(
          l.bdDuty,
          usd(k.dutyUsd),
          detail: switch (k.dutyBasis) {
            'hs' when k.dutyHsPrefix != null => '${f.pct(k.dutyPct)} · ${k.dutyHsPrefix}',
            _ => hsChapter == null ? f.pct(k.dutyPct) : l.bdDutyDetail(f.pct(k.dutyPct), hsChapter!),
          },
        ),
        row(l.bdCustomsFee, usd(k.customsFeeUsd), detail: f.pct(k.cifUsd == 0 ? 0 : k.customsFeeUsd / k.cifUsd * 100)),
        row(l.bdIva, usd(k.ivaUsd), detail: f.pct(k.ivaPct)),
        row(l.bdTotal(destName), usd(k.totalUsd), strong: true, topRule: true),
        const SizedBox(height: 10),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            Text(l.bdPerUnit(unitOne), style: t.dataStrong.copyWith(color: c.ink)),
            LandedTag(amount: f.usd(k.perUnitUsd), portName: destName),
            if (k.hasRange)
              Text(
                l.landedRange(f.usd(k.perUnitUsdLow!), f.usd(k.perUnitUsdHigh!)),
                style: t.data.copyWith(color: c.ink2),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '${l.bdInBs(f.number(k.fxRate, decimals: 2))}: ${f.ves(k.totalVes)} · ${f.ves(k.perUnitVes)}/$unitOne',
          style: t.small.copyWith(color: c.ink2, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(l.bdCartons(f.number(k.cartons), f.cbm(k.cbm)), style: t.small.copyWith(color: c.ink2, fontSize: 12)),
        const SizedBox(height: 8),
        for (final note in _notes(context))
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(note, style: t.small.copyWith(color: c.ink2, fontSize: 12)),
          ),
        Text(l.bdNote, style: t.small.copyWith(color: c.ink3, fontSize: 12)),
      ],
    );
  }
}
