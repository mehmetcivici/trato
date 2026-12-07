import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/icons.dart';
import '../../ui/pane.dart';
import '../../ui/pressable.dart';
import '../../ui/signature/order_timeline.dart';
import '../../ui/signature/route_strip.dart';
import '../../ui/states.dart';
import 'order_actions.dart';

class OrdersLayout extends StatelessWidget {
  const OrdersLayout({super.key, required this.selectedId, required this.child});
  final String? selectedId;
  final Widget child;

  @override
  Widget build(BuildContext context) => MasterDetail(
    masterWidth: LayoutSize.of(context).isExpanded ? 380 : 320,
    master: _OrderList(selectedId: selectedId, autoSelectFirst: true),
    detail: child,
    onEscape: selectedId == null ? null : () => context.go('/pedidos'),
  );
}

class OrdersIndex extends ConsumerWidget {
  const OrdersIndex({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (LayoutSize.of(context).isCompact) return const _OrderList(selectedId: null);
    final orders = ref.watch(ordersProvider);
    final first = orders.value?.firstOrNull;
    if (first == null) {
      return ColoredBox(
        color: context.c.ground,
        child: orders.isLoading
            ? const LoadingBlock()
            : EmptyState(title: context.l.ordersEmptyTitle, body: context.l.ordersEmptyBody),
      );
    }
    return _OrderDetail(id: first.id);
  }
}

class OrderDetailPage extends StatelessWidget {
  const OrderDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => _OrderDetail(id: id);
}

/// Karşı taraf: alıcı için tedarikçi, tedarikçi için alıcı şirket.
SupplierSummary _counterpart(WidgetRef ref, Order o) =>
    ref.watch(contextProvider).value?.role == AccountRole.supplier ? (o.buyer ?? o.supplier) : o.supplier;

Tone _tone(OrderStatus s) => switch (s) {
  OrderStatus.delivered => Tone.ok,
  OrderStatus.cancelled => Tone.signal,
  OrderStatus.proformaSent || OrderStatus.shipped || OrderStatus.inCustoms => Tone.tag,
  _ => Tone.sea,
};

class _OrderList extends ConsumerWidget {
  const _OrderList({required this.selectedId, this.autoSelectFirst = false});
  final String? selectedId;
  final bool autoSelectFirst;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final compact = LayoutSize.of(context).isCompact;
    final value = ref.watch(ordersProvider);
    final active =
        value.value?.where((o) => o.status != OrderStatus.delivered && o.status != OrderStatus.cancelled).length ?? 0;

    return ColoredBox(
      color: c.paper,
      child: Column(
        children: [
          PaneHeader(title: l.navOrders, subtitle: active > 0 ? l.ordersSummary(active) : null),
          Expanded(
            child: AsyncView(
              value: value,
              onRetry: () => ref.invalidate(ordersProvider),
              data: (orders) {
                if (orders.isEmpty) return EmptyState(title: l.ordersEmptyTitle, body: l.ordersEmptyBody);
                final selected = selectedId ?? (autoSelectFirst && !compact ? orders.first.id : null);
                final supplier = ref.watch(contextProvider).value?.role == AccountRole.supplier;
                final mine = [
                  for (final o in orders)
                    if (needsMyAction(supplier: supplier, order: o)) o,
                ];
                final rest = [
                  for (final o in orders)
                    if (!needsMyAction(supplier: supplier, order: o)) o,
                ];
                Widget head(String text, int n) => Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  decoration: BoxDecoration(
                    color: c.ground,
                    border: Border(bottom: BorderSide(color: c.line)),
                  ),
                  child: Text('$text · $n', style: t.label.copyWith(color: c.ink2)),
                );
                Widget rowFor(Order o) => Pressable(
                  onTap: () => context.go('/pedidos/${o.id}'),
                  selected: o.id == selected,
                  semanticLabel: o.number,
                  builder: (context, s) {
                    final on = !compact && o.id == selected;
                    final progress = o.status == OrderStatus.cancelled
                        ? 0.0
                        : (o.status.step + 1) / OrderStatus.timeline.length;
                    return Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      decoration: BoxDecoration(
                        color: on ? c.seaWash : (s.hovered ? c.hover : c.paper),
                        border: Border(
                          bottom: BorderSide(color: c.line),
                          left: BorderSide(color: on ? c.sea : Colors.transparent, width: 2),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text(o.number, style: t.dataStrong.copyWith(color: c.ink, fontSize: 14)),
                              const Spacer(),
                              Text(f.usdWhole(o.totalUsd), style: t.dataStrong.copyWith(color: c.ink, fontSize: 14)),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _counterpart(ref, o).name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.data.copyWith(color: c.ink2),
                                ),
                              ),
                              StatusLabel(l.orderStatus(o.status.wire), tone: _tone(o.status)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 4,
                                  color: c.line,
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: progress,
                                    child: Container(color: o.status == OrderStatus.delivered ? c.ok : c.sea),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${o.quote.originPort} → ${o.quote.destPort ?? ''} · ${f.dateShort(o.updatedAt)}',
                                style: t.small.copyWith(color: c.ink3),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(ordersProvider),
                  child: ListView(
                    children: [
                      if (mine.isNotEmpty) ...[head(l.orderFlowNeedsYou, mine.length), for (final o in mine) rowFor(o)],
                      if (rest.isNotEmpty) ...[
                        if (mine.isNotEmpty) head(l.orderFlowOthers, rest.length),
                        for (final o in rest) rowFor(o),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderDetail extends ConsumerWidget {
  const _OrderDetail({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final compact = LayoutSize.of(context).isCompact;
    final value = ref.watch(orderProvider(id));
    return Scaffold(
      backgroundColor: c.ground,
      body: Focus(
        autofocus: !LayoutSize.of(context).isCompact,
        child: AsyncView(
          value: value,
          onRetry: () => ref.invalidate(orderProvider(id)),
          data: (o) => Column(
            children: [
              PaneHeader(
                title: o.number,
                subtitle: _counterpart(ref, o).name,
                onBack: compact ? () => context.go('/pedidos') : null,
                actions: [
                  TButton(
                    label: context.l.openConversation,
                    kind: TButtonKind.ghost,
                    icon: AppIcons.messages,
                    small: true,
                    onPressed: () => context.go('/mensajes/${o.conversationId}'),
                  ),
                ],
              ),
              Expanded(child: _OrderBody(order: o)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderBody extends ConsumerWidget {
  const _OrderBody({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final o = order;
    final q = o.quote;
    final names = ref.watch(portNamesProvider);
    final compact = LayoutSize.of(context).isCompact;
    final paidPct = o.totalUsd == 0 ? 0.0 : (o.paidUsd / o.totalUsd).clamp(0.0, 1.0);

    final supplier = ref.watch(contextProvider).value?.role == AccountRole.supplier;
    final next = supplier ? l.orderFlowNextSupplier(o.status.wire) : l.orderNext(o.status.wire);
    final cancelNote = o.status == OrderStatus.cancelled
        ? o.events.where((e) => e.status == OrderStatus.cancelled).lastOrNull?.note
        : null;
    final actionBar = OrderActionBar(order: o, supplier: supplier);

    final summary = TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusLabel(l.orderStatus(o.status.wire), tone: _tone(o.status), filled: true),
                    const SizedBox(height: 8),
                    Text(next, style: t.body.copyWith(color: c.ink)),
                    if ((cancelNote ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(l.orderFlowCancelledNote(cancelNote!), style: t.data.copyWith(color: c.ink2)),
                      ),
                    if (o.review case final r?)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          [l.orderFlowReviewed(r.rating), if (r.comment.isNotEmpty) '«${r.comment}»'].join(' · '),
                          style: t.data.copyWith(color: c.ink2),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          actionBar,
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('\$${f.number(o.totalUsd, decimals: 2)}', style: t.priceLarge.copyWith(color: c.ink, fontSize: 24)),
              const SizedBox(width: 8),
              Text(
                '${q.incoterm.wire} ${(q.incoterm == Incoterm.cfr || q.incoterm == Incoterm.cif) && q.destPort != null ? (names[q.destPort] ?? q.destPort) : (names[q.originPort] ?? q.originPort)}',
                style: t.data.copyWith(color: c.ink2),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 6,
            color: c.line,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: paidPct,
              child: Container(color: c.ok),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              l.orderPaid(f.usd(o.paidUsd), f.usd(o.totalUsd)),
              f.pct((paidPct * 1000).round() / 10),
              if (o.balanceUsd > 0 && o.status != OrderStatus.cancelled) l.orderFlowBalance(f.usd(o.balanceUsd)),
            ].join(' · '),
            style: t.small.copyWith(color: c.ink2, fontSize: 12),
          ),
        ],
      ),
    );

    final timeline = TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.orderHistory, style: t.subheading.copyWith(color: c.ink)),
          const SizedBox(height: 14),
          OrderTimeline(order: o),
        ],
      ),
    );

    final items = TCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.orderItems, style: t.subheading.copyWith(color: c.ink)),
          const SizedBox(height: 6),
          for (final it in q.items)
            KeyValueRow(
              it.description,
              f.usd(it.lineTotalUsd),
              detail: '${l.qtyUnit(f, it.qty, it.unit)} × ${f.usd(it.unitPriceUsd)}',
            ),
          KeyValueRow(l.quoteVolume, f.cbm(q.totalCbm), divider: false),
        ],
      ),
    );

    final pays = [...o.payments]..sort((x, y) => x.reportedAt.compareTo(y.reportedAt));
    final payments = TCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.orderPayments, style: t.subheading.copyWith(color: c.ink)),
          const SizedBox(height: 6),
          if (pays.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(q.paymentTerms, style: t.data.copyWith(color: c.ink2)),
            ),
          for (var i = 0; i < pays.length; i++)
            _PaymentRow(payment: pays[i], order: o, supplier: supplier, divider: i < pays.length - 1),
        ],
      ),
    );

    final docs = [
      for (final e in o.events)
        if (e.attachmentPath != null) e,
    ];
    final documents = TCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.orderFlowDocuments, style: t.subheading.copyWith(color: c.ink)),
          const SizedBox(height: 6),
          if (docs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l.orderFlowNoDocuments, style: t.data.copyWith(color: c.ink2)),
            ),
          for (final e in docs)
            Pressable(
              onTap: () => openOrderDoc(context, ref, e.attachmentPath!),
              semanticLabel: l.orderFlowDocKind(e.status.wire),
              builder: (context, s) => Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: s.hovered ? c.hover : null,
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: Row(
                  children: [
                    Icon(AppIcons.document, size: 18, color: c.seaText),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.orderFlowDocKind(e.status.wire), style: t.dataStrong.copyWith(color: c.ink)),
                          Text(
                            '${e.attachmentPath!.split('/').last} · ${f.dateShort(e.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.small.copyWith(color: c.ink3),
                          ),
                        ],
                      ),
                    ),
                    Text(l.orderFlowOpen, style: t.label.copyWith(color: c.seaText)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    final shipping = TCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.orderShipping, style: t.subheading.copyWith(color: c.ink)),
          const SizedBox(height: 10),
          RouteStrip(
            originCode: q.originPort,
            originName: names[q.originPort] ?? q.originPort,
            destCode: q.destPort ?? '—',
            destName: names[q.destPort] ?? (q.destPort ?? '—'),
            small: true,
          ),
          const SizedBox(height: 6),
          if (o.vessel != null) KeyValueRow(l.vessel, o.vessel!),
          if (o.blNumber != null) KeyValueRow(l.blNumber, o.blNumber!),
          KeyValueRow(l.quoteLead, l.days(q.leadTimeDays), divider: false),
        ],
      ),
    );

    const gap = SizedBox(height: 14);
    return ListView(
      padding: EdgeInsets.all(compact ? 16 : 24),
      children: [
        ContentWidth(
          maxWidth: 900,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              summary,
              gap,
              timeline,
              gap,
              LayoutBuilder(
                builder: (context, box) {
                  if (box.maxWidth < 640) {
                    return Column(children: [payments, gap, documents, gap, items, gap, shipping]);
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Column(children: [payments, gap, items])),
                      const SizedBox(width: 14),
                      Expanded(child: Column(children: [documents, gap, shipping])),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ödeme satırı: yöntem · referans, tutar, durum; dekont bağlantısı; tedarikçide
/// bekleyen bildirim için "Confirmar pago".
class _PaymentRow extends ConsumerWidget {
  const _PaymentRow({required this.payment, required this.order, required this.supplier, required this.divider});
  final Payment payment;
  final Order order;
  final bool supplier;
  final bool divider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final p = payment;
    final pending = p.confirmedAt == null;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: c.line)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  [l.paymentMethod(p.method.wire), if (p.reference.isNotEmpty) p.reference].join(' · '),
                  style: t.data.copyWith(color: c.ink),
                ),
              ),
              Text(f.usd(p.amountUsd), style: t.dataStrong.copyWith(color: c.ink)),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${f.dateShort(p.reportedAt)} · ${pending ? l.paymentAwaiting : l.paymentConfirmedOn(f.dateShort(p.confirmedAt!))}',
                  style: t.small.copyWith(color: pending ? c.tagDeep : c.ok, fontSize: 12),
                ),
              ),
              if (p.proofPath != null)
                TLink(
                  label: l.orderFlowViewProof,
                  onTap: () => openOrderDoc(context, ref, p.proofPath!),
                  trailing: false,
                ),
            ],
          ),
          if (supplier && pending && order.status != OrderStatus.cancelled) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TButton(
                key: ValueKey('confirm-${p.id}'),
                label: l.orderFlowConfirmPayment,
                icon: AppIcons.check,
                kind: TButtonKind.secondary,
                small: context.isPointerPlatform,
                onPressed: () => confirmPaymentFlow(context, ref, p),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
