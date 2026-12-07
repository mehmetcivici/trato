import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../domain/catalog_admin.dart';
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
import '../../ui/pressable.dart';
import '../../ui/signature/product_card.dart';
import '../../ui/states.dart';
import 'catalog_providers.dart';
import 'terms_editor.dart';

/// Ürünlerim (`/mis-productos`): telefonda kart listesi; tablette yoğun tablo
/// (düzenleme pencerede); masaüstünde tablo + sağda düzenleme bölmesi.
/// Hızlı durum değişimi, arama/süzme, sağ tık menüsü ve klavye (↑/↓, Enter, ⌘/Ctrl+F).
/// Yeni ürün, fotoğraf ve metinler web panelinde.
class MyProductsScreen extends ConsumerStatefulWidget {
  const MyProductsScreen({super.key});

  @override
  ConsumerState<MyProductsScreen> createState() => _MyProductsScreenState();
}

class _MyProductsScreenState extends ConsumerState<MyProductsScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _tableFocus = FocusNode(debugLabel: 'my-products-table');
  ProductStatus? _filter;
  String _query = '';
  String? _selected;
  bool _editorDirty = false;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _tableFocus.dispose();
    super.dispose();
  }

  static String _fold(String s) {
    const from = 'áéíóúüñçğışöÁÉÍÓÚÜÑÇĞİŞÖ';
    const to = 'aeiouuncgisoAEIOUUNCGISO';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString().toLowerCase();
  }

  List<MyProduct> _visible(List<MyProduct> all) {
    final q = _fold(_query.trim());
    return [
      for (final p in all)
        if ((_filter == null || p.status == _filter) &&
            (q.isEmpty || _fold('${p.title.values.values.join(' ')} ${p.hsCode ?? ''}').contains(q)))
          p,
    ];
  }

  Future<bool> _confirmDiscard() async {
    if (!_editorDirty) return true;
    final l = context.l;
    final ok = await confirmDialog(
      context,
      title: l.supplierDiscardTitle,
      body: l.supplierDiscardBody,
      confirmLabel: l.supplierDiscard,
      danger: true,
    );
    if (ok) _editorDirty = false;
    return ok;
  }

  Future<void> _select(String id) async {
    if (id == _selected) return;
    if (!await _confirmDiscard()) return;
    setState(() => _selected = id);
  }

  Future<void> _setStatus(MyProduct p, ProductStatus s) async {
    if (s == p.status) return;
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(catalogAdminRepositoryProvider).setProductStatus(p.id, s);
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (s) {
            ProductStatus.active => l.supplierChangedActive,
            ProductStatus.paused => l.supplierChangedPaused,
            ProductStatus.draft => l.supplierChangedDraft,
          }),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(l, e))));
    }
  }

  Future<void> _statusMenu(MyProduct p, Offset at) async {
    final s = await showStatusMenu(context, at, p.status);
    if (s != null && mounted) await _setStatus(p, s);
  }

  /// Telefon/tablet: düzenleme alt sayfada / pencerede.
  Future<void> _openEditor(MyProduct p) async {
    var dirty = false;
    await showSheetOrDialog<void>(
      context,
      title: p.title.resolve(context.lang),
      builder: (ctx) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final nav = Navigator.of(ctx);
          if (!dirty ||
              await confirmDialog(
                ctx,
                title: ctx.l.supplierDiscardTitle,
                body: ctx.l.supplierDiscardBody,
                confirmLabel: ctx.l.supplierDiscard,
                danger: true,
              )) {
            nav.pop();
          }
        },
        child: _LiveTermsEditor(id: p.id, onDirtyChanged: (d) => dirty = d, onSaved: () => Navigator.of(ctx).pop()),
      ),
    );
  }

  Future<void> _contextMenu(MyProduct p, Offset at) async {
    final l = context.l;
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final next = p.status == ProductStatus.active ? ProductStatus.paused : ProductStatus.active;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(at & const Size(1, 1), Offset.zero & overlay.size),
      items: [
        PopupMenuItem(value: 'edit', height: context.controlHeight, child: Text(l.supplierEditTerms)),
        PopupMenuItem(
          value: 'status',
          height: context.controlHeight,
          child: Text(next == ProductStatus.paused ? l.supplierActionPause : l.supplierActionPublish),
        ),
        if (p.status == ProductStatus.active)
          PopupMenuItem(value: 'view', height: context.controlHeight, child: Text(l.supplierViewInMarket)),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'edit':
        if (LayoutSize.of(context).isExpanded) {
          await _select(p.id);
        } else {
          await _openEditor(p);
        }
      case 'status':
        await _setStatus(p, next);
      case 'view':
        context.go('/producto/${p.slug}');
    }
  }

  void _move(List<MyProduct> rows, int dir) {
    if (rows.isEmpty) return;
    final i = rows.indexWhere((p) => p.id == _selected);
    final n = (i < 0 ? 0 : i + dir).clamp(0, rows.length - 1);
    _select(rows[n].id);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final size = LayoutSize.of(context);
    final account = ref.watch(accountProvider).value;
    final value = ref.watch(myProductsProvider);
    final all = value.value ?? const <MyProduct>[];
    final rows = _visible(all);
    final compact = size.isCompact;

    final toolbar = Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, compact ? 8 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TSearchField(
            controller: _search,
            focusNode: _searchFocus,
            hint: l.supplierSearchHint,
            clearTooltip: l.supplierClearSearch,
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in <ProductStatus?>[null, ...ProductStatus.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: TChip(
                      label: s == null ? l.supplierFilterAll : statusLabel(l, s),
                      count: s == null ? all.length : all.where((p) => p.status == s).length,
                      selected: _filter == s,
                      onTap: () => setState(() => _filter = s),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final body = AsyncView(
      value: value,
      onRetry: () => ref.invalidate(myProductsProvider),
      data: (_) {
        if (all.isEmpty) return EmptyState(title: l.supplierEmptyTitle, body: l.supplierEmptyBody);
        if (rows.isEmpty) return EmptyState(title: l.supplierEmptyFilter);
        if (compact) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _ProductCardRow(
              product: rows[i],
              onEdit: () => _openEditor(rows[i]),
              onStatus: (at) => _statusMenu(rows[i], at),
              onMenu: (at) => _contextMenu(rows[i], at),
            ),
          );
        }
        final table = _ProductTable(
          rows: rows,
          selectedId: size.isExpanded ? _selected : null,
          onOpen: (p) => size.isExpanded ? _select(p.id) : _openEditor(p),
          onStatus: _statusMenu,
          onMenu: _contextMenu,
        );
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(rows, 1),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(rows, -1),
            const SingleActivator(LogicalKeyboardKey.keyF, meta: true): _searchFocus.requestFocus,
            const SingleActivator(LogicalKeyboardKey.keyF, control: true): _searchFocus.requestFocus,
          },
          child: Focus(focusNode: _tableFocus, child: table),
        );
      },
    );

    final master = ColoredBox(
      color: c.paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaneHeader(
            title: l.navMyProducts,
            subtitle: account?.companyName,
            actions: [
              TIconButton(
                icon: AppIcons.account,
                tooltip: l.supplierCompanyProfile,
                onPressed: () => context.go('/cuenta/empresa'),
              ),
            ],
          ),
          toolbar,
          Expanded(child: body),
          const Hairline(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: WebPanelNote(text: l.supplierWebPanelProducts, path: '/proveedor/productos'),
          ),
        ],
      ),
    );

    if (!size.isExpanded) return master;
    final selected = all.where((p) => p.id == _selected).firstOrNull;
    return MasterDetail(
      masterWidth: (MediaQuery.sizeOf(context).width * 0.5).clamp(560, 760),
      master: master,
      onEscape: _selected == null
          ? null
          : () async {
              if (await _confirmDiscard()) setState(() => _selected = null);
            },
      detail: ColoredBox(
        color: c.ground,
        child: selected == null
            ? _Overview(products: all)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PaneHeader(
                    title: selected.title.resolve(context.lang),
                    subtitle: l.supplierEditTerms,
                    actions: [
                      TIconButton(
                        icon: AppIcons.close,
                        tooltip: l.close,
                        onPressed: () async {
                          if (await _confirmDiscard()) setState(() => _selected = null);
                        },
                      ),
                    ],
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        TCard(
                          child: TermsEditor(product: selected, onDirtyChanged: (d) => _editorDirty = d),
                        ),
                        const SizedBox(height: 12),
                        _ProductFacts(product: selected, onStatus: (at) => _statusMenu(selected, at)),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Alt sayfada: ürün canlı listeden okunur (kayıttan sonra güncellenir).
class _LiveTermsEditor extends ConsumerWidget {
  const _LiveTermsEditor({required this.id, this.onSaved, this.onDirtyChanged});
  final String id;
  final VoidCallback? onSaved;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(myProductsProvider).value?.where((p) => p.id == id).firstOrNull;
    if (p == null) return const LoadingBlock();
    return TermsEditor(product: p, onSaved: onSaved, onDirtyChanged: onDirtyChanged);
  }
}

/// Uyarılar: eksik çeviri (sahte çeviri yok), fiyatsız, paketlemesiz (navlun yok).
List<String> _warnings(L10n l, MyProduct p) => [
  if (p.tiers.isEmpty) l.supplierWarnNoPrice,
  if (!p.hasPacking) l.supplierWarnNoPacking,
  if (p.missingLangs.isNotEmpty) l.supplierWarnMissingLangs(p.missingLangs.map((x) => x.toUpperCase()).join(', ')),
];

String _fob(BuildContext context, MyProduct p) {
  final f = context.fmt;
  final a = p.priceAtMoqUsd;
  final b = p.bestPriceUsd;
  if (a == null) return '—';
  return b == null || b == a ? f.usd(a) : '${f.usd(a)} → ${f.usd(b)}';
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({required this.status, required this.onTap});
  final ProductStatus status;
  final void Function(Offset at) onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    return Builder(
      builder: (bctx) => Pressable(
        onTap: () {
          final box = bctx.findRenderObject()! as RenderBox;
          onTap(box.localToGlobal(Offset(0, box.size.height)));
        },
        semanticLabel: l.supplierChangeStatus(statusLabel(l, status)),
        builder: (context, s) => FocusRing(
          visible: s.focused,
          child: Container(
            constraints: BoxConstraints(minHeight: context.isPointerPlatform ? 28 : 44),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: s.hovered ? c.hover : Colors.transparent,
              border: Border.all(color: s.hovered ? c.lineStrong : c.line),
              borderRadius: Shape.r2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusLabel(statusLabel(l, status), tone: statusTone(status)),
                Icon(AppIcons.expand, size: 16, color: c.ink3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Telefon kartı.
class _ProductCardRow extends ConsumerWidget {
  const _ProductCardRow({required this.product, required this.onEdit, required this.onStatus, required this.onMenu});
  final MyProduct product;
  final VoidCallback onEdit;
  final void Function(Offset) onStatus;
  final void Function(Offset) onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final p = product;
    final title = p.title.resolve(context.lang);
    final warn = _warnings(l, p);
    final img = p.imagePath == null
        ? null
        : ref.read(catalogRepositoryProvider).catalogImageUrl(ImageRef.thumbOf(p.imagePath!));
    return Pressable(
      onTap: onEdit,
      onLongPress: onMenu,
      onSecondaryTap: onMenu,
      semanticLabel: title,
      builder: (context, s) => TCard(
        padding: const EdgeInsets.all(12),
        borderColor: s.hovered ? c.lineStrong : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 56,
                  child: ProductImage(title: '', url: img, aspect: 1, bordered: true),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.subheading.copyWith(color: c.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${l.moqLine(l.qtyUnit(f, p.moq, p.unit))} · ${l.days(p.leadTimeDays)} · ${p.fobPort}',
                        style: t.data.copyWith(color: c.ink2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _StatusButton(status: p.status, onTap: onStatus),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _fob(context, p),
                    textAlign: TextAlign.right,
                    style: t.dataStrong.copyWith(color: c.ink, fontSize: 14),
                  ),
                ),
              ],
            ),
            if (warn.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(warn.join(' · '), style: t.small.copyWith(color: c.tagDeep, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Yoğun tablo (tablet/masaüstü).
class _ProductTable extends StatelessWidget {
  const _ProductTable({
    required this.rows,
    required this.selectedId,
    required this.onOpen,
    required this.onStatus,
    required this.onMenu,
  });
  final List<MyProduct> rows;
  final String? selectedId;
  final void Function(MyProduct) onOpen;
  final void Function(MyProduct, Offset) onStatus;
  final void Function(MyProduct, Offset) onMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final head = t.label.copyWith(color: c.ink3);

    Widget cells(List<Widget> w) => Row(
      children: [
        Expanded(flex: 10, child: w[0]),
        SizedBox(width: 132, child: w[1]),
        SizedBox(width: 86, child: w[2]),
        SizedBox(width: 120, child: w[3]),
        SizedBox(width: 62, child: w[4]),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: cells([
            Text(l.supplierColProduct, style: head),
            Text(l.supplierColStatus, style: head),
            Text(l.supplierColMoq, style: head, textAlign: TextAlign.right),
            Text(l.supplierColFob, style: head, textAlign: TextAlign.right),
            Text(l.supplierColLead, style: head, textAlign: TextAlign.right),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final p = rows[i];
              final on = p.id == selectedId;
              final warn = _warnings(l, p);
              return Pressable(
                onTap: () => onOpen(p),
                onSecondaryTap: (at) => onMenu(p, at),
                onLongPress: (at) => onMenu(p, at),
                selected: on,
                semanticLabel: p.title.resolve(context.lang),
                builder: (context, s) => Container(
                  padding: const EdgeInsets.fromLTRB(14, 7, 16, 7),
                  decoration: BoxDecoration(
                    color: on ? c.seaWash : (s.hovered ? c.hover : c.paper),
                    border: Border(
                      bottom: BorderSide(color: c.line),
                      left: BorderSide(color: on ? c.sea : Colors.transparent, width: 2),
                    ),
                  ),
                  child: cells([
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.title.resolve(context.lang),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyStrong.copyWith(color: c.ink, fontSize: 13.5),
                          ),
                          Text(
                            [
                              if (p.hsCode != null) p.hsCode!,
                              // Fiyatsızsa "Sin precios" uyarısı zaten var; kademe sayısı tekrar etmez.
                              if (p.tiers.isNotEmpty) l.supplierTierCount(p.tiers.length),
                              ...warn,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.small.copyWith(color: warn.isEmpty ? c.ink3 : c.tagDeep),
                          ),
                        ],
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _StatusButton(status: p.status, onTap: (at) => onStatus(p, at)),
                    ),
                    Text(
                      l.qtyUnit(f, p.moq, p.unit),
                      textAlign: TextAlign.right,
                      style: t.data.copyWith(color: c.ink),
                    ),
                    Text(
                      _fob(context, p),
                      textAlign: TextAlign.right,
                      style: t.dataStrong.copyWith(color: c.ink),
                    ),
                    Text(
                      l.days(p.leadTimeDays),
                      textAlign: TextAlign.right,
                      style: t.data.copyWith(color: c.ink2),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Düzenleme bölmesinin altı: durum, liman, paketleme, pazardaki adres.
class _ProductFacts extends StatelessWidget {
  const _ProductFacts({required this.product, required this.onStatus});
  final MyProduct product;
  final void Function(Offset) onStatus;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final f = context.fmt;
    final p = product;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l.supplierColStatus, style: context.t.data.copyWith(color: c.ink2)),
              ),
              _StatusButton(status: p.status, onTap: onStatus),
            ],
          ),
          const SizedBox(height: 6),
          KeyValueRow(l.supplierFobPort, p.fobPort),
          if (p.hsCode != null) KeyValueRow(l.supplierHsCode, p.hsCode!),
          KeyValueRow(
            l.supplierPacking,
            p.hasPacking ? '${f.qty(p.unitsPerCarton!)} · ${f.number(p.cartonCbm!, decimals: 3)} m³' : '—',
          ),
          KeyValueRow(l.supplierUpdated, f.dateTime(p.updatedAt.toLocal()), divider: false),
          if (p.status == ProductStatus.active)
            Align(
              alignment: Alignment.centerLeft,
              child: TLink(label: l.supplierViewInMarket, onTap: () => context.go('/producto/${p.slug}')),
            ),
        ],
      ),
    );
  }
}

/// Seçim yokken masaüstünün sağ bölmesi: katalog özeti (boş bölme bırakılmaz).
class _Overview extends StatelessWidget {
  const _Overview({required this.products});
  final List<MyProduct> products;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    int n(bool Function(MyProduct) w) => products.where(w).length;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(l.supplierOverviewTitle, style: t.title.copyWith(color: c.ink)),
        const SizedBox(height: 4),
        Text(l.supplierOverviewBody, style: t.body.copyWith(color: c.ink2)),
        const SizedBox(height: 16),
        TCard(
          child: Column(
            children: [
              KeyValueRow(l.supplierStatusActive, '${n((p) => p.status == ProductStatus.active)}'),
              KeyValueRow(l.supplierStatusDraft, '${n((p) => p.status == ProductStatus.draft)}'),
              KeyValueRow(l.supplierStatusPaused, '${n((p) => p.status == ProductStatus.paused)}'),
              KeyValueRow(l.supplierWarnNoPrice, '${n((p) => p.tiers.isEmpty)}'),
              KeyValueRow(l.supplierWarnNoPacking, '${n((p) => !p.hasPacking)}'),
              KeyValueRow(l.supplierOverviewMissingLangs, '${n((p) => p.missingLangs.isNotEmpty)}', divider: false),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(l.supplierOverviewKeys, style: t.data.copyWith(color: c.ink3)),
      ],
    );
  }
}
