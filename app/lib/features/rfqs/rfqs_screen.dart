import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../core/numbers.dart';
import '../../data/repositories.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/dialog.dart';
import '../../ui/field.dart';
import '../../ui/icons.dart';
import '../../ui/pane.dart';
import '../../ui/signature/rfq_row.dart';
import '../../ui/states.dart';

/// Süzgeç: tümü / benim taleplerim.
final rfqMineOnlyProvider = NotifierProvider<_MineOnly, bool>(_MineOnly.new);

class _MineOnly extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = v;
}

class RfqsLayout extends StatelessWidget {
  const RfqsLayout({super.key, required this.selectedId, required this.child});
  final String? selectedId;
  final Widget child;

  @override
  Widget build(BuildContext context) => MasterDetail(
    masterWidth: LayoutSize.of(context).isExpanded ? 440 : 340,
    master: _RfqList(selectedId: selectedId, autoSelectFirst: true),
    detail: child,
    onEscape: selectedId == null ? null : () => context.go('/solicitudes'),
  );
}

class RfqsIndex extends ConsumerWidget {
  const RfqsIndex({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (LayoutSize.of(context).isCompact) return const _RfqList(selectedId: null);
    final value = ref.watch(rfqsProvider);
    final first = _filtered(ref).firstOrNull;
    if (first != null) return _RfqDetail(id: first.id);
    // Yükleniyor / hata / boş ayrı (boş "Mis solicitudes" süzgeci dahil): sonsuz iskelet yok.
    final Widget body;
    if (value.hasValue) {
      body = EmptyState(title: context.l.rfqsEmptyTitle, body: context.l.rfqsLead, icon: AppIcons.rfqs);
    } else if (value.hasError) {
      body = ErrorState(error: value.error!, onRetry: () => ref.invalidate(rfqBoardProvider));
    } else {
      body = const LoadingBlock();
    }
    return ColoredBox(color: context.c.ground, child: body);
  }
}

class RfqDetailPage extends StatelessWidget {
  const RfqDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => _RfqDetail(id: id);
}

List<RfqItem> _filtered(WidgetRef ref) {
  final all = ref.watch(rfqsProvider).value ?? const <RfqItem>[];
  final mine = ref.watch(rfqMineOnlyProvider);
  return mine ? all.where((r) => r.mine).toList() : all;
}

class _RfqList extends ConsumerWidget {
  const _RfqList({required this.selectedId, this.autoSelectFirst = false});
  final String? selectedId;
  final bool autoSelectFirst;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final now = ref.watch(clockProvider)();
    final mine = ref.watch(rfqMineOnlyProvider);
    final value = ref.watch(rfqsProvider);
    final compact = LayoutSize.of(context).isCompact;

    return ColoredBox(
      color: c.paper,
      child: Column(
        children: [
          PaneHeader(
            title: l.rfqsTitle,
            actions: [
              if (ref.watch(contextProvider).value?.role != AccountRole.supplier)
                TButton(label: l.rfqNew, icon: AppIcons.add, small: true, onPressed: () => showNewRfq(context, ref)),
            ],
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.rfqsLead, style: t.data.copyWith(color: c.ink2)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TChip(
                      label: l.rfqFilterAll,
                      selected: !mine,
                      onTap: () => ref.read(rfqMineOnlyProvider.notifier).set(false),
                    ),
                    const SizedBox(width: 6),
                    TChip(
                      label: l.rfqFilterMine,
                      selected: mine,
                      onTap: () => ref.read(rfqMineOnlyProvider.notifier).set(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: AsyncView(
              value: value,
              onRetry: () => ref.invalidate(rfqBoardProvider),
              data: (_) {
                final list = _filtered(ref);
                if (list.isEmpty) {
                  return EmptyState(
                    title: l.rfqFilterMine,
                    body: l.rfqsLead,
                    action: TButton(label: l.rfqNew, onPressed: () => showNewRfq(context, ref)),
                  );
                }
                final selected = selectedId ?? (autoSelectFirst && !compact ? list.first.id : null);
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(rfqBoardProvider),
                  child: ListView(
                    children: [
                      for (final r in list)
                        RfqRow(
                          rfq: r,
                          now: now,
                          selected: !compact && r.id == selected,
                          onTap: () => context.go('/solicitudes/${r.id}'),
                        ),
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

class _RfqDetail extends ConsumerWidget {
  const _RfqDetail({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final names = ref.watch(portNamesProvider);
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final now = ref.watch(clockProvider)();
    final value = ref.watch(rfqsProvider);
    final all = value.value;
    final onBoard = all?.where((x) => x.id == id).firstOrNull;
    // Pano yalnız açık talepleri verir; kapanmış/ödüllendirilmiş/süresi dolmuş talep
    // (ör. sohbetteki talep kartından) tablodan okunur (inceleme D9).
    final direct = all != null && onBoard == null ? ref.watch(rfqByIdProvider(id)) : null;
    final r = onBoard ?? direct?.value;
    final compact = LayoutSize.of(context).isCompact;

    if (r == null) {
      return ColoredBox(
        color: c.ground,
        child: all == null
            ? (value.hasError
                  ? ErrorState(error: value.error!, onRetry: () => ref.invalidate(rfqBoardProvider))
                  : const LoadingBlock())
            : direct!.hasValue
            ? EmptyState(title: l.notFound)
            : direct.hasError
            ? ErrorState(error: direct.error!, onRetry: () => ref.invalidate(rfqByIdProvider(id)))
            : const LoadingBlock(),
      );
    }
    final open = r.status == RfqStatus.open && r.expiresAt.isAfter(now);
    final cat = cats.where((x) => x.id == r.categoryId).firstOrNull;
    final lang = context.lang;
    final translated = r.lang != lang && r.translations.containsKey(lang);

    Widget fact(String k, String v) => KeyValueRow(k, v);

    return Scaffold(
      backgroundColor: c.ground,
      body: Focus(
        autofocus: !LayoutSize.of(context).isCompact,
        child: Column(
          children: [
            PaneHeader(
              title: cat?.name.resolve(lang) ?? l.rfqsTitle,
              subtitle: l.ago(r.createdAt, now),
              onBack: compact ? () => context.go('/solicitudes') : null,
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.all(compact ? 16 : 24),
                children: [
                  ContentWidth(
                    maxWidth: 760,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(r.titleIn(lang), style: t.title.copyWith(color: c.ink)),
                            ),
                            if (!open)
                              StatusLabel(
                                l.rfqStatus(r.status == RfqStatus.open ? RfqStatus.expired.wire : r.status.wire),
                              ),
                            if (r.mine) StatusLabel(l.rfqMine, tone: Tone.sea, filled: true),
                            if (r.quotedByMe) StatusLabel(l.rfqFlowQuoted, tone: Tone.ok, filled: true),
                          ],
                        ),
                        if (open && ref.watch(contextProvider).value?.role == AccountRole.supplier) ...[
                          const SizedBox(height: 12),
                          _QuoteRfqButton(rfq: r),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (r.buyerRegion != null) Text(r.buyerRegion!, style: t.data.copyWith(color: c.ink2)),
                            if (r.buyerVerified)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(AppIcons.verified, size: 14, color: c.seaText),
                                  const SizedBox(width: 3),
                                  Text(l.rfqVerifiedBuyer, style: t.data.copyWith(color: c.seaText)),
                                ],
                              ),
                            if (translated)
                              Text(l.rfqOriginal(l.langName(r.lang)), style: t.small.copyWith(color: c.ink3)),
                          ],
                        ),
                        const SizedBox(height: 18),
                        LayoutBuilder(
                          builder: (context, box) {
                            final quotes = TCard(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text('${r.quoteCount}', style: t.priceLarge.copyWith(color: c.ink)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(l.rfqQuotesLabel(r.quoteCount), style: t.data.copyWith(color: c.ink2)),
                                  ),
                                ],
                              ),
                            );
                            final factsCard = TCard(
                              padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                              child: Column(
                                children: [
                                  fact(l.rfqFormQty, l.qtyUnit(f, r.qty, r.unit)),
                                  if (r.targetPriceUsd != null) fact(l.factTarget, f.usd(r.targetPriceUsd!)),
                                  fact(l.rfqFormPort, '${names[r.destPort] ?? r.destPort} · ${r.destPort}'),
                                  if (r.neededBy != null) fact(l.factNeededBy, f.date(r.neededBy!)),
                                  KeyValueRow(l.factExpires, f.date(r.expiresAt), divider: false),
                                ],
                              ),
                            );
                            if (box.maxWidth < 520) {
                              return Column(children: [factsCard, const SizedBox(height: 10), quotes]);
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: factsCard),
                                const SizedBox(width: 12),
                                Expanded(flex: 2, child: quotes),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        if (r.detailsIn(lang).isNotEmpty)
                          TCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(l.rfqDetails, style: t.subheading.copyWith(color: c.ink)),
                                const SizedBox(height: 6),
                                Text(r.detailsIn(lang), style: t.body.copyWith(color: c.ink2, height: 1.5)),
                              ],
                            ),
                          ),
                        const SizedBox(height: 16),
                        Text(l.rfqsLead, style: t.data.copyWith(color: c.ink3)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Yeni talep formu (telefonda alt sayfa, geniş ekranda pencere).
Future<void> showNewRfq(BuildContext context, WidgetRef ref) async {
  final id = await showSheetOrDialog<String>(context, title: context.l.rfqNew, builder: (_) => const _RfqForm());
  if (id != null && context.mounted) {
    ref.invalidate(rfqBoardProvider);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.l.rfqPublished)));
    context.go('/solicitudes/$id');
  }
}

class _RfqForm extends ConsumerStatefulWidget {
  const _RfqForm();

  @override
  ConsumerState<_RfqForm> createState() => _RfqFormState();
}

class _RfqFormState extends ConsumerState<_RfqForm> {
  final _title = TextEditingController();
  final _details = TextEditingController();
  final _qty = TextEditingController();
  final _target = TextEditingController();
  String _unit = 'pcs';
  late String _port = ref.read(settingsProvider).destPort;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _qty.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l = context.l;
    final lang = context.lang;
    // Ortak kural (core/numbers.dart): belirsiz yazım (en'de "0,4", es'te "1.5") sayıya çevrilmez.
    final qty = parseDecimal(_qty.text, lang);
    final target = parseDecimal(_target.text, lang);
    if (qty != null && qty.isNaN || target != null && (target.isNaN || target < 0)) {
      setState(() => _error = l.rfqFormNumberInvalid);
      return;
    }
    if (_title.text.trim().length < 4 || qty == null || qty <= 0) {
      setState(() => _error = l.rfqFormInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(rfqRepositoryProvider)
          .create(
            title: _title.text.trim(),
            details: _details.text.trim(),
            qty: qty,
            unit: _unit,
            destPort: _port,
            targetPriceUsd: target,
          );
      if (mounted) Navigator.of(context).pop(r.id);
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final names = ref.watch(portNamesProvider);
    final dests =
        ref.watch(portsProvider).value?.where((p) => !p.isOrigin).map((p) => p.code).toList() ?? const ['VELAG'];
    const units = ['pcs', 'box', 'm2', 'kg', 'set', 'ton'];
    final numeric = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TField(label: l.rfqFormTitle, hint: l.rfqFormTitleHint, controller: _title),
        const SizedBox(height: 12),
        TField(label: l.rfqFormDetails, controller: _details, maxLines: 4, minLines: 3),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TField(
                label: l.rfqFormQty,
                controller: _qty,
                keyboardType: TextInputType.number,
                inputFormatters: numeric,
              ),
            ),
            const SizedBox(width: 10),
            TSelect<String>(
              label: l.rfqFormUnit,
              value: _unit,
              items: units,
              labelOf: l.unitMany,
              onChanged: (u) => setState(() => _unit = u),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(l.rfqFormPort, style: context.t.label.copyWith(color: context.c.ink2)),
        const SizedBox(height: 6),
        TSegmented<String>(
          value: _port,
          items: dests,
          labelOf: (c) => names[c] ?? c,
          onChanged: (p) => setState(() => _port = p),
          expand: true,
        ),
        const SizedBox(height: 12),
        TField(
          label: l.rfqFormTarget,
          controller: _target,
          keyboardType: TextInputType.number,
          inputFormatters: numeric,
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: context.t.data.copyWith(color: context.c.signal)),
        ],
        const SizedBox(height: 16),
        TButton(label: l.rfqPublish, expand: true, loading: _busy, onPressed: _submit),
      ],
    );
  }
}

/// Tedarikçi: "Cotizar" → `start_conversation_from_rfq` → sohbet (ilk mesaj
/// `kind='rfq'`) → teklif formu (talebe bağlı).
class _QuoteRfqButton extends ConsumerStatefulWidget {
  const _QuoteRfqButton({required this.rfq});
  final RfqItem rfq;

  @override
  ConsumerState<_QuoteRfqButton> createState() => _QuoteRfqButtonState();
}

class _QuoteRfqButtonState extends ConsumerState<_QuoteRfqButton> {
  bool _busy = false;
  String? _error;

  Future<void> _go() async {
    if (_busy) return;
    final l = context.l;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final conv = await ref
          .read(messagingRepositoryProvider)
          .startConversationFromRfq(widget.rfq.id, lang: context.lang);
      if (mounted) context.go('/mensajes/$conv/cotizar?rfq=${widget.rfq.id}');
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            TButton(
              label: widget.rfq.quotedByMe ? l.rfqFlowQuoteAgain : l.rfqFlowQuote,
              icon: AppIcons.rfqs,
              loading: _busy,
              onPressed: _go,
            ),
            if (widget.rfq.quotedByMe) ...[
              const SizedBox(width: 10),
              Flexible(
                child: Text(l.rfqFlowQuotedHint, style: context.t.data.copyWith(color: context.c.ink2)),
              ),
            ],
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_error!, style: context.t.data.copyWith(color: context.c.signal)),
          ),
      ],
    );
  }
}
