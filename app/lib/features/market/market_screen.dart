import 'dart:async';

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
import '../../ui/pressable.dart';
import '../../ui/signature/product_card.dart';
import '../../ui/signature/rfq_row.dart';
import '../../ui/pane.dart';
import '../../ui/signature/tag_shape.dart';
import '../../ui/states.dart';
import '../favorites/favorite_button.dart';

/// Pazar: açılış ekranı pazarın kendisidir (BRIEF §3). İlk ekranda arama,
/// kategoriler, son talepler ve ürünler; fiyat, liman ve gün görünür.
class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key});

  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _category;
  ProductSort _sort = ProductSort.relevance;

  // Sonsuz kaydırma: ilk sayfa sağlayıcıdan (önbellek → ağ), sonrakiler burada.
  final List<ProductListItem> _more = [];
  ProductQuery? _moreFor;
  bool _loadingMore = false;

  Future<void> _loadMore() async {
    final q = _productQuery;
    final first = ref.read(productsProvider(q)).value?.value;
    if (first == null || _loadingMore) return;
    if (_moreFor != q) {
      _more.clear();
      _moreFor = q;
    }
    final loaded = first.items.length + _more.length;
    if (loaded >= first.total) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref
          .read(catalogRepositoryProvider)
          .listProducts(
            ProductQuery(
              destPort: q.destPort,
              query: q.query,
              categoryId: q.categoryId,
              sort: q.sort,
              limit: q.limit,
              offset: loaded,
            ),
          );
      if (mounted && _moreFor == q) setState(() => _more.addAll(page.items));
    } catch (_) {
      // Ağ hatası: kullanıcı yeniden kaydırınca tekrar denenir.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  /// Liste sonuna 600 dp kala sonraki sayfayı ister.
  Widget _paged(Widget list) => NotificationListener<ScrollNotification>(
    onNotification: (n) {
      if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600) unawaited(_loadMore());
      return false;
    },
    child: list,
  );

  String? _imageUrl(ProductListItem p) =>
      p.imagePath == null ? null : ref.read(catalogRepositoryProvider).catalogImageUrl(ImageRef.thumbOf(p.imagePath!));

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = v.trim());
    });
  }

  ProductQuery get _productQuery =>
      ProductQuery(destPort: ref.read(settingsProvider).destPort, query: _query, categoryId: _category, sort: _sort);

  Future<void> _refresh() async {
    _more.clear();
    ref.invalidate(productsProvider(_productQuery));
    ref.invalidate(rfqBoardProvider);
    await ref.read(productsProvider(_productQuery).future);
  }

  @override
  Widget build(BuildContext context) {
    final size = LayoutSize.of(context);
    ref.watch(settingsProvider.select((s) => s.destPort));
    return ColoredBox(
      color: context.c.ground,
      child: switch (size) {
        LayoutSize.expanded => _expanded(context),
        LayoutSize.medium => _medium(context),
        LayoutSize.compact => _compact(context),
      },
    );
  }

  // ───────────────────────── Parçalar ─────────────────────────

  Widget _searchField(BuildContext context, {bool short = false}) => TSearchField(
    controller: _search,
    focusNode: ref.watch(searchFocusProvider),
    hint: short ? context.l.searchHintShort : context.l.searchHint,
    onChanged: _onSearch,
    shortcutHint: 'K',
    clearTooltip: context.l.searchClear,
  );

  Widget _portSelect(BuildContext context, {bool compact = false}) {
    final ports = ref.watch(portsProvider).value?.where((p) => !p.isOrigin).toList() ?? const <Port>[];
    final current = ref.watch(settingsProvider).destPort;
    if (ports.isEmpty) return const SizedBox.shrink();
    final value = ports.firstWhere((p) => p.code == current, orElse: () => ports.first);
    return TSelect<Port>(
      value: value,
      items: ports,
      compact: compact,
      labelOf: (p) => p.name,
      detailOf: (p) => p.code,
      label: compact ? null : null,
      leading: Text(context.l.destPortLabel, style: context.t.label.copyWith(color: context.c.ink2)),
      onChanged: (p) => ref.read(settingsProvider.notifier).setDestPort(p.code),
    );
  }

  Widget _categoryChips(BuildContext context, {EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 16)}) {
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final l = context.l;
    return SizedBox(
      height: context.isPointerPlatform ? 30 : 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        children: [
          TChip(label: l.categoriesAll, selected: _category == null, onTap: () => setState(() => _category = null)),
          for (final cat in cats) ...[
            const SizedBox(width: 6),
            TChip(
              label: cat.name.resolve(context.lang),
              selected: _category == cat.id,
              onTap: () => setState(() => _category = _category == cat.id ? null : cat.id),
            ),
          ],
        ],
      ),
    );
  }

  String _sortLabel(L10n l, ProductSort s) => switch (s) {
    ProductSort.relevance => l.sortRelevance,
    ProductSort.landedAsc => l.sortLanded,
    ProductSort.priceAsc => l.sortPrice,
    ProductSort.newest => l.sortNewest,
  };

  /// Son talepler. Geniş alanda (sütun başına ≥ 440 dp) tam genişlik, en çok
  /// [columns] sütunlu derli toplu şerit: satırlar aynı yükseklikte, sütunlar
  /// ince çizgiyle ayrılır. Dar alanda tek sütun, en çok [narrowMax] satır
  /// (başlıklar kesilmesin).
  Widget _rfqs(BuildContext context, {int max = 5, int columns = 1, int? narrowMax}) {
    final l = context.l;
    final c = context.c;
    final now = ref.watch(clockProvider)();
    return AsyncView(
      value: ref.watch(rfqsProvider),
      onRetry: () => ref.invalidate(rfqBoardProvider), // kaynak akış (rfqsProvider türetilmiş)
      loading: const LoadingBlock(rows: 3, padding: EdgeInsets.zero),
      data: (rfqs) {
        Widget row(RfqItem r) => RfqRow(rfq: r, now: now, dense: true, onTap: () => context.go('/solicitudes/${r.id}'));

        Widget list(int cols) {
          final shown = rfqs.take(cols > 1 ? max : (narrowMax ?? max)).toList();
          if (cols <= 1) return Column(children: [for (final r in shown) row(r)]);
          // Tek kalan hücre boş bırakılır ama alt çizgisi sürer.
          final filler = DecoratedBox(
            decoration: BoxDecoration(
              color: c.paper,
              border: Border(bottom: BorderSide(color: c.line)),
            ),
          );
          return Column(
            children: [
              for (var i = 0; i < shown.length; i += cols)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = 0; j < cols; j++) ...[
                        if (j > 0) ColoredBox(color: c.line, child: const SizedBox(width: 1)),
                        Expanded(child: i + j < shown.length ? row(shown[i + j]) : filler),
                      ],
                    ],
                  ),
                ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: l.recentRfqsTitle,
              count: '${rfqs.length}',
              trailing: TLink(label: l.seeAll, onTap: () => context.go('/solicitudes')),
            ),
            Container(
              decoration: BoxDecoration(
                color: c.paper,
                borderRadius: Shape.r4,
                border: Border.all(color: c.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: columns <= 1
                  ? list(1)
                  : LayoutBuilder(builder: (context, box) => list((box.maxWidth / 440).floor().clamp(1, columns))),
            ),
          ],
        );
      },
    );
  }

  Widget _productsHeader(BuildContext context, int? count, {bool withSort = true, String? subtitle}) {
    final l = context.l;
    return SectionHeader(
      title: l.productsTitle,
      count: count == null ? null : '$count',
      subtitle: subtitle,
      trailing: withSort
          ? TSelect<ProductSort>(
              value: _sort,
              items: ProductSort.values,
              compact: true,
              labelOf: (s) => _sortLabel(l, s),
              leading: Icon(AppIcons.sort, size: 16, color: context.c.ink2),
              onChanged: (s) => setState(() => _sort = s),
            )
          : null,
    );
  }

  /// Ürün ızgarası; sütun sayısı genişliğe göre (en dar kart 196 dp).
  Widget _grid(BuildContext context, List<ProductListItem> items, {required int minCols}) {
    final portName = ref.watch(portNamesProvider)[ref.watch(settingsProvider).destPort] ?? '';
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 12.0;
        final cols = ((box.maxWidth + gap) / (196 + gap)).floor().clamp(minCols, 6);
        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += cols) {
          rows.add(
            Padding(
              padding: EdgeInsets.only(bottom: i + cols < items.length ? gap : 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var j = 0; j < cols; j++) ...[
                    if (j > 0) const SizedBox(width: gap),
                    Expanded(
                      child: i + j < items.length
                          ? ProductCard(
                              item: items[i + j],
                              portName: portName,
                              imageUrl: _imageUrl(items[i + j]),
                              cornerAction: FavoriteButton(productId: items[i + j].id, onCard: true),
                              onTap: () => context.go('/producto/${items[i + j].slug}'),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      },
    );
  }

  Widget _products(BuildContext context, {required int minCols, bool withSort = true}) {
    final l = context.l;
    final q = _productQuery;
    final value = ref.watch(productsProvider(q));
    final fresh = value.value;
    final more = _moreFor == q ? _more : const <ProductListItem>[];
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _productsHeader(
          context,
          fresh?.value.total,
          withSort: withSort,
          subtitle: fresh == null ? null : l.lastUpdated(l.ago(fresh.fetchedAt, now)),
        ),
        AsyncView(
          value: value.whenData((f) => [...f.value.items, ...more]),
          onRetry: () => ref.invalidate(productsProvider(q)),
          loading: const LoadingBlock(rows: 4, padding: EdgeInsets.zero),
          data: (items) => items.isEmpty
              ? TCard(
                  child: EmptyState(
                    icon: AppIcons.search,
                    title: l.noResultsTitle(_query),
                    body: l.noResultsBody,
                    action: TButton(
                      label: l.postRfqCta,
                      kind: TButtonKind.secondary,
                      onPressed: () => context.go('/solicitudes'),
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _grid(context, items, minCols: minCols),
                    if (fresh != null && items.length < fresh.value.total)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Center(
                          child: _loadingMore
                              ? const SizedBox(width: 160, child: LinearProgressIndicator(minHeight: 2))
                              : TButton(
                                  label: l.loadMore(fresh.value.total - items.length),
                                  kind: TButtonKind.secondary,
                                  onPressed: _loadMore,
                                ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  // ───────────────────────── Düzenler ─────────────────────────

  Widget _expanded(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];

    Widget filterRow(String label, bool on, VoidCallback onTap) => Pressable(
      onTap: onTap,
      selected: on,
      semanticLabel: label,
      builder: (context, s) => Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: on ? c.seaWash : (s.hovered ? c.hover : Colors.transparent),
          borderRadius: Shape.r4,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.t.body.copyWith(
            fontSize: 13.5,
            color: on ? c.seaText : c.ink,
            fontVariations: on ? const [FontVariation('wght', 600), FontVariation('wdth', 100)] : null,
          ),
        ),
      ),
    );

    return Column(
      children: [
        Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: c.paper,
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: _searchField(context)),
                ),
              ),
              const SizedBox(width: 16),
              _portSelect(context),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 216,
                decoration: BoxDecoration(
                  color: c.paper,
                  border: Border(right: BorderSide(color: c.line)),
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(8, 18, 8, 18),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                      child: Text(l.categoriesTitle, style: context.t.label.copyWith(color: c.ink3)),
                    ),
                    filterRow(l.categoriesAll, _category == null, () => setState(() => _category = null)),
                    for (final cat in cats)
                      filterRow(
                        cat.name.resolve(context.lang),
                        _category == cat.id,
                        () => setState(() => _category = cat.id),
                      ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                      child: Text(l.sortLabel, style: context.t.label.copyWith(color: c.ink3)),
                    ),
                    for (final s in ProductSort.values)
                      filterRow(_sortLabel(l, s), _sort == s, () => setState(() => _sort = s)),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: _paged(
                    ListView(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                      children: [
                        _rfqs(context, max: 4, columns: 2, narrowMax: 3),
                        const SizedBox(height: 28),
                        _products(context, minCols: 3, withSort: false),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _medium(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: c.paper,
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _searchField(context)),
                  const SizedBox(width: 12),
                  _portSelect(context),
                ],
              ),
              const SizedBox(height: 10),
              _categoryChips(context, padding: EdgeInsets.zero),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: _paged(
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                children: [
                  _rfqs(context, max: 4, columns: 2, narrowMax: 3),
                  const SizedBox(height: 24),
                  _products(context, minCols: 3),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _compact(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
          decoration: BoxDecoration(
            color: c.paper,
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Logo(height: 20),
                  const Spacer(),
                  _portSelect(context, compact: true),
                  if (HeaderExtras.maybeOf(context) case final extra?) extra.trailing,
                ],
              ),
              const SizedBox(height: 8),
              Padding(padding: const EdgeInsets.only(right: 8), child: _searchField(context, short: true)),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: _paged(
              ListView(
                padding: const EdgeInsets.only(top: 12, bottom: 24),
                children: [
                  _categoryChips(context),
                  const SizedBox(height: 18),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _rfqs(context, max: 2)),
                  const SizedBox(height: 20),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _products(context, minCols: 2)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
