import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/pressable.dart';

/// Sohbette `kind='rfq'` mesajı: konuşmanın açıldığı talep (başlık, miktar, liman).
/// Talep panosundaki detaya gider.
class RfqMessageCard extends ConsumerWidget {
  const RfqMessageCard({super.key, required this.rfqId, required this.time});
  final String rfqId;
  final String time;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final r = ref.watch(rfqByIdProvider(rfqId)).value;
    if (r == null) return const SizedBox(height: 40);
    final names = ref.watch(portNamesProvider);
    final lang = context.lang;
    return Pressable(
      onTap: () => context.go('/solicitudes/${r.id}'),
      semanticLabel: r.titleIn(lang),
      builder: (context, s) => Container(
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: c.paper,
          borderRadius: Shape.r4,
          border: Border.all(color: s.hovered ? c.lineStrong : c.line),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: c.sea),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l.rfqFlowCardTitle, style: t.small.copyWith(color: c.ink3)),
                      const SizedBox(height: 2),
                      Text(r.titleIn(lang), style: t.subheading.copyWith(color: c.ink, fontSize: 13.5)),
                      const SizedBox(height: 4),
                      Text(
                        '${l.qtyUnit(f, r.qty, r.unit)} · ${names[r.destPort] ?? r.destPort} · $time',
                        style: t.data.copyWith(color: c.ink2),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
