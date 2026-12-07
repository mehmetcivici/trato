import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../data/repositories.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/field.dart';
import '../../ui/icons.dart';
import '../../ui/pane.dart';
import '../../ui/signature/volume_bar.dart';
import '../../ui/states.dart';
import '../messages/messages_screen.dart';
import 'quote_form_model.dart';

/// `/mensajes/:id/cotizar[?rfq=]` — tedarikçinin teklif formu.
/// Telefon ve tablette tam bölme; masaüstünde sohbetin yanında (sohbet solda
/// görünür kalır, konuşma listesi bu sırada gizlenir).
class QuoteComposePage extends ConsumerWidget {
  const QuoteComposePage({super.key, required this.conversationId, this.rfqId});
  final String conversationId;
  final String? rfqId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = QuoteForm(conversationId: conversationId, rfqId: rfqId);
    if (!LayoutSize.of(context).isExpanded) return form;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: ChatPage(conversationId: conversationId, embedded: true)),
        const Hairline(vertical: true),
        SizedBox(width: 640, child: form),
      ],
    );
  }
}

/// Hazır ödeme şartlarının metni (teklife alıcının dilinde — es — yazılır).
Map<PaymentPreset, String> buyerPresetTexts() {
  final es = lookupL10n(const Locale('es'));
  return {for (final p in PaymentPreset.values) p: es.quoteFormPreset(p.name)};
}

class QuoteForm extends ConsumerStatefulWidget {
  const QuoteForm({super.key, required this.conversationId, this.rfqId});
  final String conversationId;
  final String? rfqId;

  @override
  ConsumerState<QuoteForm> createState() => _QuoteFormState();
}

class _QuoteFormState extends ConsumerState<QuoteForm> {
  QuoteFormModel? _model;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _model?.dispose();
    super.dispose();
  }

  QuoteFormModel _build(List<QuotableProduct> products, RfqItem? rfq) {
    final account = ref.read(contextProvider).value?.account;
    final origin = account?.mainPort ?? (products.isEmpty ? 'TRMER' : products.first.fobPort);
    final usable = (ref.read(referenceProvider).value?.value.constants['usable_cbm'] as Map?)?['40HC'];
    final m = QuoteFormModel(
      lang: context.lang,
      today: ref.read(clockProvider)(),
      originPort: origin,
      destPort: 'VELAG',
      products: products,
      usableCbm: usable is num ? usable.toDouble() : 68,
      rfq: rfq,
    );
    m.addListener(() => setState(() {}));
    return m;
  }

  Future<void> _submit() async {
    // Kısayol (Cmd/Ctrl+Enter) düğmenin `loading` korumasını atlar: çift teklif olmasın.
    if (_busy) return;
    final m = _model!;
    final l = context.l;
    final presets = buyerPresetTexts();
    setState(() {
      m.showErrors = true;
      _error = null;
    });
    if (m.issues(presets).isNotEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(messagingRepositoryProvider).sendQuote(widget.conversationId, m.toDraft(presets));
      if (!mounted) return;
      ref.invalidate(rfqBoardProvider);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(l.quoteFormSent)));
      context.go('/mensajes/${widget.conversationId}');
    } on RepoException catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final products = ref.watch(quotableProductsProvider);
    final rfq = widget.rfqId == null
        ? const AsyncValue<RfqItem?>.data(null)
        : ref.watch(rfqByIdProvider(widget.rfqId!));
    final conv = ref.watch(conversationsProvider).value?.where((x) => x.id == widget.conversationId).firstOrNull;
    final size = LayoutSize.of(context);

    Widget body;
    if (products.hasError) {
      body = ErrorState(error: products.error!, onRetry: () => ref.invalidate(quotableProductsProvider));
    } else if (!products.hasValue || rfq.isLoading) {
      body = const LoadingBlock();
    } else {
      _model ??= _build(products.value!, rfq.value);
      body = _FormBody(
        model: _model!,
        conversationId: widget.conversationId,
        busy: _busy,
        error: _error,
        onSubmit: _submit,
      );
    }

    return Scaffold(
      backgroundColor: c.ground,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter, meta: true): () => _model == null ? null : _submit(),
          const SingleActivator(LogicalKeyboardKey.enter, control: true): () => _model == null ? null : _submit(),
        },
        child: Column(
          children: [
            PaneHeader(
              title: l.quoteFormTitle,
              subtitle: conv?.counterpart.name,
              onBack: size.isExpanded ? null : () => context.go('/mensajes/${widget.conversationId}'),
              actions: [
                if (size.isExpanded)
                  TIconButton(
                    icon: AppIcons.close,
                    tooltip: l.closePane,
                    onPressed: () => context.go('/mensajes/${widget.conversationId}'),
                  ),
              ],
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _FormBody extends ConsumerWidget {
  const _FormBody({
    required this.model,
    required this.conversationId,
    required this.busy,
    required this.error,
    required this.onSubmit,
  });

  final QuoteFormModel model;
  final String conversationId;
  final bool busy;
  final String? error;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final m = model;
    final names = ref.watch(portNamesProvider);
    final ports = ref.watch(portsProvider).value ?? const <Port>[];
    final origins = [
      for (final p in ports)
        if (p.isOrigin) p.code,
    ];
    final dests = [
      for (final p in ports)
        if (!p.isOrigin) p.code,
    ];
    final openRfqs = ref.watch(conversationOpenRfqsProvider(conversationId)).value ?? const <RfqItem>[];
    final rfqs = {
      for (final r in [?m.rfq, ...openRfqs]) r.id: r,
    };
    final presets = buyerPresetTexts();
    final issues = m.showErrors ? m.issues(presets) : const <QuoteFormIssue>{};
    final lang = context.lang;

    Widget section(String title, Widget child, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: t.subheading.copyWith(color: c.ink)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );

    Widget label(String s) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(s, style: t.label.copyWith(color: c.ink2)),
    );

    final rfqLink = rfqs.isEmpty
        ? null
        : section(
            l.quoteFormLinkRfq,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TSelect<String>(
                  value: m.rfqId ?? '',
                  items: ['', ...rfqs.keys],
                  expand: true,
                  labelOf: (id) => id.isEmpty ? l.quoteFormNoRfq : rfqs[id]!.titleIn(lang),
                  onChanged: (id) {
                    m.rfqId = id.isEmpty ? null : id;
                    final r = rfqs[id];
                    if (r != null) m.destPort = r.destPort;
                    m.changed();
                  },
                ),
                if (rfqs[m.rfqId] case final r?)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      l.quoteFormRfqAsked(l.qtyUnit(f, r.qty, r.unit), names[r.destPort] ?? r.destPort),
                      style: t.data.copyWith(color: c.ink2),
                    ),
                  ),
              ],
            ),
          );

    final items = section(
      l.quoteFormItems,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (m.products.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(l.quoteFormNoProducts, style: t.data.copyWith(color: c.ink2)),
            ),
          LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 560;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide) _TableHeader(),
                  for (var i = 0; i < m.lines.length; i++)
                    _LineEditor(key: ValueKey(m.lines[i].key), model: m, line: m.lines[i], index: i, wide: wide),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TButton(
              label: l.quoteFormAddLine,
              icon: AppIcons.add,
              kind: TButtonKind.secondary,
              onPressed: m.addFreeLine,
            ),
          ),
        ],
      ),
    );

    final terms = section(
      l.quoteFormTerms,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label(l.quoteFormIncoterm),
          TSegmented<Incoterm>(
            value: m.incoterm,
            items: Incoterm.values,
            labelOf: (i) => i.wire,
            onChanged: (i) {
              m.incoterm = i;
              m.changed();
            },
            expand: true,
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final origin = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  label(l.quoteFormOrigin),
                  TSegmented<String>(
                    value: origins.contains(m.originPort) || origins.isEmpty ? m.originPort : origins.first,
                    items: origins.isEmpty ? [m.originPort] : origins,
                    labelOf: (p) => names[p] ?? p,
                    onChanged: (p) {
                      m.originPort = p;
                      m.changed();
                    },
                    expand: true,
                  ),
                ],
              );
              final dest = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  label(l.quoteFormDest),
                  TSegmented<String>(
                    value: m.destPort ?? (dests.isEmpty ? 'VELAG' : dests.first),
                    items: dests.isEmpty ? [m.destPort ?? 'VELAG'] : dests,
                    labelOf: (p) => box.maxWidth < 560 ? p : (names[p] ?? p),
                    onChanged: (p) {
                      m.destPort = p;
                      m.changed();
                    },
                    expand: true,
                  ),
                  if (issues.contains(QuoteFormIssue.dest)) _ErrorLine(l.quoteFormErrDest),
                ],
              );
              // Yan yana yalnız liman adları sığacak genişlikte (607 dp'de "İstanbul (Amba…" kesiliyordu).
              if (box.maxWidth < 720) return Column(children: [origin, const SizedBox(height: 12), dest]);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: origin),
                  const SizedBox(width: 12),
                  Expanded(flex: 3, child: dest),
                ],
              );
            },
          ),
          if (m.includesFreight) ...[
            const SizedBox(height: 12),
            label(l.quoteFormFreight),
            _SyncField(
              value: m.freight,
              numeric: true,
              invalid: issues.contains(QuoteFormIssue.freight),
              semanticLabel: l.quoteFormFreight,
              onChanged: (v) {
                m.freight = v;
                m.changed();
              },
            ),
            if (issues.contains(QuoteFormIssue.freight)) _ErrorLine(l.quoteFormErrFreight),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    label(l.quoteFormLead),
                    _SyncField(
                      value: m.lead,
                      numeric: true,
                      integer: true,
                      invalid: issues.contains(QuoteFormIssue.lead),
                      semanticLabel: l.quoteFormLead,
                      onChanged: m.setLead,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    label(l.quoteFormValidDays),
                    _SyncField(
                      value: '${m.validUntil.difference(m.today).inDays}',
                      numeric: true,
                      integer: true,
                      invalid: issues.contains(QuoteFormIssue.valid),
                      semanticLabel: l.quoteFormValidDays,
                      onChanged: (v) {
                        final d = parseNum(v, m.lang);
                        if (d == null || d != d.roundToDouble()) return;
                        m.validUntil = DateTime(m.today.year, m.today.month, m.today.day + d.round());
                        m.changed();
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(l.quoteFormValidUntil(f.date(m.validUntil)), style: t.small.copyWith(color: c.ink2)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          label(l.quoteFormPayment),
          TSelect<PaymentPreset>(
            value: m.preset,
            items: PaymentPreset.values,
            expand: true,
            labelOf: (p) => l.quoteFormPreset(p.name),
            onChanged: (p) {
              m.preset = p;
              m.changed();
            },
          ),
          if (m.preset == PaymentPreset.other) ...[
            const SizedBox(height: 8),
            _SyncField(
              value: m.paymentOther,
              hint: l.quoteFormPaymentOther,
              invalid: issues.contains(QuoteFormIssue.payment),
              semanticLabel: l.quoteFormPaymentOther,
              onChanged: (v) {
                m.paymentOther = v;
                m.changed();
              },
            ),
          ],
          const SizedBox(height: 12),
          label(l.quoteFormNotes),
          _SyncField(
            value: m.notes,
            maxLines: 3,
            semanticLabel: l.quoteFormNotes,
            onChanged: (v) {
              m.notes = v;
              m.changed();
            },
          ),
        ],
      ),
    );

    final messages = <String>[
      if (issues.contains(QuoteFormIssue.noItems)) l.quoteFormErrNoItems,
      if (issues.contains(QuoteFormIssue.items)) l.quoteFormErrLine(m.firstBadLine ?? 1),
      if (issues.contains(QuoteFormIssue.freight)) l.quoteFormErrFreight,
      if (issues.contains(QuoteFormIssue.dest)) l.quoteFormErrDest,
      if (issues.contains(QuoteFormIssue.valid)) l.quoteFormErrValid,
      if (issues.contains(QuoteFormIssue.lead)) l.quoteFormErrLead,
      if (issues.contains(QuoteFormIssue.payment)) l.quoteFormErrPayment,
      ?error,
    ];

    final port = m.includesFreight ? (m.destPort ?? '') : m.originPort;
    final summary = Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.quoteTotal(m.incoterm.wire, names[port] ?? port),
                      style: t.small.copyWith(color: c.ink2, fontSize: 12),
                    ),
                    Text(
                      '\$${f.number(m.totalUsd, decimals: 2)}',
                      style: t.priceLarge.copyWith(color: c.ink, fontSize: 22),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${f.cbm(m.totalCbm)} · ${l.quoteFormFill(f.pct(double.parse(m.pctOf40hc.toStringAsFixed(1))))}',
                      style: t.data.copyWith(color: m.pctOf40hc > 100 ? c.signal : c.ink2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 120,
                child: VolumeBar(
                  capacity: m.usableCbm,
                  volume: m.totalCbm,
                  semanticLabel: l.quoteFormFill(f.pct(m.pctOf40hc.roundToDouble())),
                ),
              ),
            ],
          ),
          for (final msg in messages) _ErrorLine(msg),
          const SizedBox(height: 10),
          TButton(label: l.quoteFormSend, icon: AppIcons.send, expand: true, loading: busy, onPressed: onSubmit),
        ],
      ),
    );

    return Column(
      children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), children: [?rfqLink, items, terms]),
        ),
        summary,
      ],
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(text, style: context.t.data.copyWith(color: context.c.signal)),
  );
}

const double _wQty = 92, _wUnit = 84, _wPrice = 96, _wCbm = 76, _wAmount = 92, _wRemove = 36;

class _TableHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final h = context.t.small.copyWith(color: context.c.ink3);
    Widget cell(String s, double w) => SizedBox(
      width: w,
      child: Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Text(s, style: h, textAlign: TextAlign.right),
      ),
    );
    return Container(
      padding: const EdgeInsets.only(bottom: 5),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.c.line)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(l.colDescription, style: h)),
          cell(l.colQty, _wQty),
          cell(l.quoteFormUnit, _wUnit),
          cell(l.colUnitPrice, _wPrice),
          cell(l.quoteFormCbm, _wCbm),
          cell(l.colAmount, _wAmount),
          const SizedBox(width: _wRemove),
        ],
      ),
    );
  }
}

/// Bir kalem: ürün seçici, açıklama, miktar, birim, fiyat, m³, tutar.
class _LineEditor extends StatelessWidget {
  const _LineEditor({super.key, required this.model, required this.line, required this.index, required this.wide});
  final QuoteFormModel model;
  final QuoteLine line;
  final int index;
  final bool wide;

  static const _units = ['pcs', 'box', 'set', 'kg', 'm2', 'm', 'ton'];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final m = model;
    final bad = m.showErrors ? m.lineIssues(line) : const LineIssues();
    final p = m.productOf(line);
    final list = m.listPrice(line);
    final price = parseNum(line.price, m.lang);
    final showTier = p != null && list != null && price != null && (price - list).abs() > 0.00001;

    final product = TSelect<String>(
      value: line.productId ?? '',
      items: ['', for (final x in m.products) x.id],
      compact: true,
      labelOf: (id) => id.isEmpty
          ? l.quoteFormFreeLine
          : (m.products.where((x) => x.id == id).firstOrNull?.title.resolve(context.lang) ?? id),
      onChanged: (id) => m.setLineProduct(line, id.isEmpty ? null : m.products.firstWhere((x) => x.id == id)),
    );
    final desc = _SyncField(
      value: line.description,
      invalid: bad.description,
      hint: l.colDescription,
      semanticLabel: '${l.colDescription} ${index + 1}',
      onChanged: (v) {
        line.description = v;
        m.changed();
      },
    );
    final qty = _SyncField(
      value: line.qty,
      numeric: true,
      invalid: bad.qty,
      semanticLabel: '${l.colQty} ${index + 1}',
      onChanged: (v) => m.setQty(line, v),
    );
    final unit = TSelect<String>(
      value: _units.contains(line.unit) ? line.unit : 'pcs',
      items: _units,
      expand: true,
      labelOf: l.unitMany,
      onChanged: (u) {
        line.unit = u;
        m.changed();
      },
    );
    final priceField = _SyncField(
      value: line.price,
      numeric: true,
      invalid: bad.price,
      semanticLabel: '${l.colUnitPrice} ${index + 1}',
      onChanged: (v) => m.setPrice(line, v),
    );
    final cbm = _SyncField(
      value: line.cbm,
      numeric: true,
      invalid: bad.cbm,
      semanticLabel: '${l.quoteFormCbm} ${index + 1}',
      onChanged: (v) => m.setCbm(line, v),
    );
    final amount = Text(
      '\$${f.number(m.lineAmount(line), decimals: 2)}',
      style: t.dataStrong.copyWith(color: c.ink),
      textAlign: TextAlign.right,
    );
    final remove = TIconButton(
      icon: AppIcons.close,
      tooltip: l.quoteFormRemoveLine,
      onPressed: () => m.removeLine(line),
    );

    final info = <Widget>[
      if (p != null)
        Text(
          '${l.moqLine(l.qtyUnit(f, p.moq, p.unit))} · ${l.days(p.leadTimeDays)}',
          style: t.small.copyWith(color: c.ink3),
        ),
      if (m.belowMoq(line))
        Text(l.quoteFormBelowMoq(l.qtyUnit(f, p!.moq, p.unit)), style: t.small.copyWith(color: c.signal)),
      if (showTier) TLink(label: l.quoteFormUseTier(f.usd(list)), onTap: () => m.useTierPrice(line), trailing: false),
    ];

    if (wide) {
      Widget cell(Widget w, double width) => SizedBox(
        width: width,
        child: Padding(padding: const EdgeInsets.only(left: 6), child: w),
      );
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 220), child: product),
                const SizedBox(width: 8),
                Expanded(child: desc),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: Wrap(spacing: 10, runSpacing: 2, children: info)),
                cell(qty, _wQty),
                cell(unit, _wUnit),
                cell(priceField, _wPrice),
                cell(cbm, _wCbm),
                cell(amount, _wAmount),
                SizedBox(width: _wRemove, child: remove),
              ],
            ),
          ],
        ),
      );
    }

    Widget labeled(String s, Widget w) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s, style: t.small.copyWith(color: c.ink3)),
        const SizedBox(height: 3),
        w,
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 12),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: Shape.r4,
        border: Border.all(color: bad.any ? c.signal : c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('${index + 1}', style: t.dataStrong.copyWith(color: c.ink3)),
              const SizedBox(width: 8),
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: product),
              ),
              remove,
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                desc,
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: labeled(l.colQty, qty)),
                    const SizedBox(width: 8),
                    Expanded(child: labeled(l.quoteFormUnit, unit)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: labeled(l.colUnitPrice, priceField)),
                    const SizedBox(width: 8),
                    Expanded(child: labeled(l.quoteFormCbm, cbm)),
                  ],
                ),
                if (info.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 10, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: info),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(l.colAmount, style: t.small.copyWith(color: c.ink3)),
                    ),
                    amount,
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Model değerini izleyen metin alanı: kullanıcı yazarken dokunulmaz,
/// odak dışındayken model değişirse (kademe fiyatı, m³) metni günceller.
class _SyncField extends StatefulWidget {
  const _SyncField({
    required this.value,
    required this.onChanged,
    this.numeric = false,
    this.integer = false,
    this.invalid = false,
    this.hint,
    this.maxLines = 1,
    this.semanticLabel,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool numeric;
  final bool integer;
  final bool invalid;
  final String? hint;
  final int maxLines;
  final String? semanticLabel;

  @override
  State<_SyncField> createState() => _SyncFieldState();
}

class _SyncFieldState extends State<_SyncField> {
  late final _ctl = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void didUpdateWidget(_SyncField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _ctl.text != widget.value) _ctl.text = widget.value;
  }

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    OutlineInputBorder b(Color color, [double w = 1]) => OutlineInputBorder(
      borderRadius: Shape.r4,
      borderSide: BorderSide(color: color, width: w),
    );
    return Semantics(
      label: widget.semanticLabel,
      textField: true,
      child: TextField(
        controller: _ctl,
        focusNode: _focus,
        onChanged: widget.onChanged,
        maxLines: widget.maxLines,
        minLines: 1,
        textAlign: widget.numeric ? TextAlign.right : TextAlign.start,
        keyboardType: widget.numeric
            ? TextInputType.numberWithOptions(decimal: !widget.integer)
            : (widget.maxLines > 1 ? TextInputType.multiline : TextInputType.text),
        inputFormatters: widget.numeric
            ? [FilteringTextInputFormatter.allow(widget.integer ? RegExp(r'[0-9]') : RegExp(r'[0-9.,]'))]
            : null,
        style: widget.numeric
            ? context.t.dataStrong.copyWith(color: c.ink, fontSize: 14)
            : context.t.body.copyWith(color: c.ink),
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.hint,
          hintStyle: context.t.body.copyWith(color: c.ink3),
          filled: true,
          fillColor: c.paper,
          hoverColor: Colors.transparent,
          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: context.isPointerPlatform ? 9 : 13),
          border: b(widget.invalid ? c.signal : c.line),
          enabledBorder: b(widget.invalid ? c.signal : c.line),
          focusedBorder: b(widget.invalid ? c.signal : c.sea, 1.5),
        ),
      ),
    );
  }
}
