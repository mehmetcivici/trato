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
import '../../ui/field.dart';
import '../../ui/icons.dart';
import '../../ui/pane.dart';
import '../../ui/signature/chat_bubble.dart';
import '../../ui/signature/volume_bar.dart';
import '../../ui/signature/landed_cost_breakdown.dart';
import '../../ui/signature/order_timeline.dart';
import '../../ui/signature/price_tag.dart';
import '../../ui/signature/product_card.dart';
import '../../ui/signature/quote_card.dart';
import '../../ui/signature/rfq_row.dart';
import '../../ui/signature/route_strip.dart';
import '../../ui/signature/supplier_badge.dart';
import '../../ui/signature/tag_shape.dart';
import '../../ui/states.dart';

/// Bileşen galerisi (hata ayıklama rotası `/dev/galeria`): bütün bileşenler,
/// durumlarıyla, sabit veriyle tek sayfada.
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  final _search = TextEditingController(text: 'termo');
  final _empty = TextEditingController();
  String _port = 'VELAG';
  double _qty = 1200;
  bool _toggle = true;
  bool _chip = true;

  @override
  void dispose() {
    _search.dispose();
    _empty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final names = ref.watch(portNamesProvider);
    final now = ref.watch(clockProvider)();
    final products = ref.watch(productsProvider(const ProductQuery())).value?.value.items ?? const <ProductListItem>[];
    final rfqs = ref.watch(rfqsProvider).value ?? const <RfqItem>[];
    final orders = ref.watch(ordersProvider).value ?? const <Order>[];
    final messages = ref.watch(messagesProvider('c-karadeniz')).value ?? const <Message>[];
    final denizli = ref.watch(messagesProvider('c-denizli')).value ?? const <Message>[];
    final sentQuote = ref.watch(quoteProvider('q-karadeniz-1')).value;
    final acceptedQuote = ref.watch(quoteProvider('q-ova-1')).value;
    final product = ref.watch(productProvider(('termo-acero-inox-1l', 'VELAG'))).value;
    final landed = ref.watch(landedCostProvider(('p-termo-1l', _qty, _port))).value;
    final compact = LayoutSize.of(context).isCompact;
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];

    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.title.copyWith(color: c.ink)),
          const SizedBox(height: 10),
          TCard(
            child: Wrap(spacing: 16, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.start, children: children),
          ),
        ],
      ),
    );

    Widget cell(double width, Widget child, [String? caption]) => SizedBox(
      width: compact ? double.infinity : width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (caption != null) ...[Text(caption, style: t.small.copyWith(color: c.ink3)), const SizedBox(height: 6)],
          child,
        ],
      ),
    );

    final translated = messages.where((m) => !m.mine && m.kind == MessageKind.text).firstOrNull;
    final mine = messages.where((m) => m.mine && m.kind == MessageKind.text).firstOrNull;
    final untranslated = denizli.where((m) => !m.mine).firstOrNull;
    final shipped = orders.where((o) => o.status == OrderStatus.shipped).firstOrNull;
    final production = orders.where((o) => o.status == OrderStatus.inProduction).firstOrNull;

    return Scaffold(
      backgroundColor: c.ground,
      body: SafeArea(
        child: Column(
          children: [
            PaneHeader(
              title: l.galleryTitle,
              subtitle: '/dev/galeria',
              onBack: () => context.canPop() ? context.pop() : context.go('/cuenta'),
              leading: const Logo(height: 18, showWordmark: false),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.all(compact ? 12 : 24),
                children: [
                  ContentWidth(
                    maxWidth: 1200,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        section(l.galleryPrice, [
                          cell(260, const Logo(height: 28), 'Logo'),
                          cell(
                            260,
                            PriceTag(
                              fob: f.usd(4.10),
                              unit: l.unitOne('pcs'),
                              fobPort: 'TRMER',
                              landed: f.usd(6.21),
                              portName: 'La Guaira',
                              size: TagSize.sm,
                            ),
                            'PriceTag · sm',
                          ),
                          cell(
                            300,
                            PriceTag(
                              fob: f.usd(4.10),
                              unit: l.unitOne('pcs'),
                              fobPort: 'TRMER',
                              landed: f.usd(6.21),
                              portName: 'La Guaira',
                            ),
                            'PriceTag · md',
                          ),
                          cell(
                            360,
                            PriceTag(
                              fob: f.usd(4.10),
                              unit: l.unitOne('pcs'),
                              fobPort: 'TRMER',
                              landed: f.usd(6.21),
                              portName: 'Puerto Cabello',
                              size: TagSize.lg,
                            ),
                            'PriceTag · lg',
                          ),
                          cell(
                            160,
                            LandedTag(amount: f.usd(0.052), portName: 'Maracaibo', stacked: true),
                            'LandedTag · stacked',
                          ),
                          if (landed != null && product != null)
                            cell(
                              420,
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TQtyStepper(
                                    value: _qty,
                                    onChanged: (v) => setState(() => _qty = v),
                                    unitLabel: l.unitMany('pcs'),
                                    steps: const [500, 1000, 3000],
                                    min: 500,
                                    format: f.qty,
                                  ),
                                  const SizedBox(height: 8),
                                  TSegmented<String>(
                                    value: _port,
                                    items: const ['VELAG', 'VEPBL', 'VEMAR'],
                                    labelOf: (p) => names[p] ?? p,
                                    onChanged: (p) => setState(() => _port = p),
                                    expand: true,
                                  ),
                                  const SizedBox(height: 14),
                                  LandedCostBreakdown(
                                    cost: landed,
                                    unit: 'pcs',
                                    originName: names[landed.originPort] ?? landed.originPort,
                                    destName: names[landed.destPort] ?? landed.destPort,
                                    hsChapter: '96',
                                  ),
                                ],
                              ),
                              'LandedCostBreakdown',
                            ),
                        ]),
                        section(l.galleryLogistics, [
                          cell(360, const VolumeBar(capacity: 68, volume: 0), 'VolumeBar · 0 / 68'),
                          cell(360, const VolumeBar(capacity: 68, volume: 8), 'VolumeBar · 8 / 68'),
                          cell(360, const VolumeBar(capacity: 68, volume: 41.5), 'VolumeBar · 41,5 / 68'),
                          cell(
                            480,
                            const RouteStrip(
                              originCode: 'TRMER',
                              originName: 'Mersin',
                              destCode: 'VELAG',
                              destName: 'La Guaira',
                              days: 24,
                            ),
                            'RouteStrip',
                          ),
                          cell(
                            240,
                            const RouteStrip(
                              originCode: 'TRIST',
                              originName: 'İstanbul (Ambarlı)',
                              destCode: 'VEMAR',
                              destName: 'Maracaibo',
                              days: 33,
                              small: true,
                            ),
                            'RouteStrip · < 300',
                          ),
                        ]),
                        section(l.galleryCards, [
                          for (final p in products.take(3))
                            cell(
                              230,
                              ProductCard(item: p, portName: names['VELAG'] ?? 'La Guaira', onTap: () {}),
                              'ProductCard',
                            ),
                          cell(
                            180,
                            products.isEmpty
                                ? const SizedBox()
                                : ProductCard(item: products.last, portName: 'La Guaira', onTap: () {}),
                            'ProductCard · < 210',
                          ),
                          if (product != null) cell(360, SupplierBadge(supplier: product.supplier), 'SupplierBadge'),
                          cell(
                            480,
                            Container(
                              decoration: BoxDecoration(border: Border.all(color: c.line)),
                              child: Column(
                                children: [for (final r in rfqs.take(3)) RfqRow(rfq: r, now: now, onTap: () {})],
                              ),
                            ),
                            'RfqRow',
                          ),
                        ]),
                        section(l.galleryChat, [
                          if (translated != null)
                            cell(
                              460,
                              ChatBubble(
                                message: translated,
                                readerLang: context.lang,
                                counterpartLang: 'tr',
                                time: '11:40',
                              ),
                              'ChatBubble · tr → ${context.lang}',
                            ),
                          if (mine != null)
                            cell(
                              460,
                              ChatBubble(message: mine, readerLang: context.lang, counterpartLang: 'tr', time: '09:12'),
                              'ChatBubble · mine',
                            ),
                          if (untranslated != null)
                            cell(
                              460,
                              ChatBubble(
                                message: untranslated,
                                readerLang: context.lang,
                                time: '17:45',
                                onRequestTranslation: () {},
                              ),
                              'ChatBubble · translation_unavailable',
                            ),
                          cell(
                            460,
                            SystemLine(text: l.sysOrderStatus(l.orderStatus('shipped')), time: '18:00'),
                            'SystemLine',
                          ),
                          if (sentQuote != null)
                            cell(
                              560,
                              QuoteCard(
                                quote: sentQuote,
                                supplierName: 'Karadeniz Metal',
                                portNames: names,
                                canRespond: true,
                                onRespond: (accept) =>
                                    ref.read(messagingRepositoryProvider).respondQuote(sentQuote.id, accept: accept),
                              ),
                              'QuoteCard · ${l.quoteStatus('sent')}',
                            ),
                          if (acceptedQuote != null)
                            cell(
                              340,
                              QuoteCard(
                                quote: acceptedQuote,
                                supplierName: 'Ova Gıda',
                                portNames: names,
                                onViewOrder: (_) {},
                              ),
                              'QuoteCard · < 380',
                            ),
                        ]),
                        section(l.galleryOrder, [
                          if (shipped != null)
                            cell(
                              900,
                              OrderTimeline(order: shipped, layout: TimelineLayout.horizontal),
                              'OrderTimeline · horizontal',
                            ),
                          if (production != null)
                            cell(
                              360,
                              OrderTimeline(order: production, layout: TimelineLayout.vertical),
                              'OrderTimeline · vertical',
                            ),
                          if (shipped != null)
                            cell(
                              360,
                              OrderTimeline(order: shipped, layout: TimelineLayout.vertical, compact: true),
                              'compact',
                            ),
                        ]),
                        section(l.galleryButtons, [
                          TButton(label: l.quoteAccept, icon: AppIcons.check, onPressed: () {}),
                          TButton(label: l.sampleOutline, kind: TButtonKind.secondary, onPressed: () {}),
                          TButton(
                            label: l.sampleGhost,
                            kind: TButtonKind.ghost,
                            trailingIcon: AppIcons.chevron,
                            onPressed: () {},
                          ),
                          TButton(label: l.sampleDanger, kind: TButtonKind.danger, onPressed: () {}),
                          TButton(label: l.sampleDisabled, onPressed: null),
                          TButton(label: l.deliverySending, loading: true, onPressed: () {}),
                          TButton(label: l.rfqNew, small: true, icon: AppIcons.add, onPressed: () {}),
                          TIconButton(icon: AppIcons.share, tooltip: l.share, onPressed: () {}),
                          TIconButton(icon: AppIcons.panel, tooltip: l.openContext, selected: true, onPressed: () {}),
                          TIconButton(
                            icon: AppIcons.messages,
                            tooltip: l.navMessages,
                            bordered: true,
                            badge: const CountBadge(3),
                            onPressed: () {},
                          ),
                          TLink(label: l.seeAll, onTap: () {}),
                        ]),
                        section(l.galleryInputs, [
                          cell(
                            360,
                            TSearchField(
                              controller: _search,
                              hint: l.searchHint,
                              onChanged: (_) {},
                              clearTooltip: l.searchClear,
                            ),
                            'TSearchField',
                          ),
                          cell(
                            360,
                            TSearchField(controller: _empty, hint: l.searchHint, onChanged: (_) {}, shortcutHint: 'K'),
                            'TSearchField · ${context.shortcutModifier}K',
                          ),
                          cell(
                            260,
                            TField(label: l.rfqFormQty, hint: '1.200', keyboardType: TextInputType.number),
                            'TField',
                          ),
                          cell(260, TField(label: l.paymentReference, errorText: l.rfqFormInvalid), 'TField · error'),
                          cell(
                            260,
                            TSelect<String>(
                              value: _port,
                              items: const ['VELAG', 'VEPBL', 'VEMAR'],
                              labelOf: (p) => names[p] ?? p,
                              detailOf: (p) => p,
                              label: l.destPortTitle,
                              onChanged: (p) => setState(() => _port = p),
                            ),
                            'TSelect',
                          ),
                          cell(
                            360,
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                TChip(
                                  label: l.categoriesAll,
                                  selected: _chip,
                                  onTap: () => setState(() => _chip = !_chip),
                                ),
                                for (final cat in cats.take(2))
                                  TChip(
                                    label: cat.name.resolve(context.lang),
                                    selected: !_chip,
                                    count: 12,
                                    onTap: () => setState(() => _chip = !_chip),
                                  ),
                              ],
                            ),
                            'TChip',
                          ),
                          cell(
                            200,
                            Row(
                              children: [
                                TToggle(value: _toggle, onChanged: (v) => setState(() => _toggle = v)),
                                const SizedBox(width: 8),
                                TToggle(value: !_toggle, onChanged: (v) => setState(() => _toggle = !v)),
                              ],
                            ),
                            'TToggle',
                          ),
                          cell(
                            420,
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                StatusLabel(l.orderStatus('in_production'), tone: Tone.sea),
                                StatusLabel(l.orderStatus('proforma_sent'), tone: Tone.tag, filled: true),
                                StatusLabel(l.orderStatus('delivered'), tone: Tone.ok),
                                StatusLabel(l.orderStatus('cancelled'), tone: Tone.signal, filled: true),
                                StatusLabel(l.quoteStatus('expired')),
                                const CountBadge(2),
                                const CountBadge(128),
                                const VerificationMark(Verification.verified),
                                const VerificationMark(Verification.pending),
                              ],
                            ),
                            'StatusLabel · CountBadge · VerificationMark',
                          ),
                        ]),
                        section(l.galleryStates, [
                          cell(360, const LoadingBlock(padding: EdgeInsets.zero), 'LoadingBlock'),
                          cell(
                            360,
                            EmptyState(
                              title: l.ordersEmptyTitle,
                              body: l.ordersEmptyBody,
                              action: TButton(label: l.goHome, kind: TButtonKind.secondary, onPressed: () {}),
                            ),
                            'EmptyState',
                          ),
                          cell(360, ErrorState(error: Exception('x'), onRetry: () {}), 'ErrorState'),
                          cell(480, const OfflineStrip(queued: 2), 'OfflineStrip'),
                        ]),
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
