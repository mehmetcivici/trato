import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/breakpoints.dart';
import '../../core/ids.dart';
import '../../core/share.dart';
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
import '../../ui/pressable.dart';
import '../../ui/signature/landed_cost_breakdown.dart';
import '../../ui/signature/price_tag.dart';
import '../../ui/signature/product_card.dart';
import '../../ui/signature/supplier_badge.dart';
import '../../ui/states.dart';
import '../favorites/favorite_button.dart';

class ProductScreen extends ConsumerWidget {
  const ProductScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final port = ref.watch(settingsProvider.select((s) => s.destPort));
    final value = ref.watch(productProvider((slug, port)));
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    final c = context.c;
    final l = context.l;

    return Scaffold(
      backgroundColor: c.ground,
      body: AsyncView(
        value: value,
        onRetry: () => ref.invalidate(productProvider((slug, port))),
        data: (p) {
          final cat = categories.where((x) => x.id == p.categoryId).firstOrNull;
          final catName = p.categoryName ?? cat?.name;
          final title = p.title.resolve(context.lang);
          return Column(
            children: [
              PaneHeader(
                title: title,
                onBack: () => context.canPop() ? context.pop() : context.go('/'),
                titleWidget: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: l.navMarket,
                        style: context.t.label.copyWith(color: c.ink2),
                      ),
                      if (catName != null) ...[
                        TextSpan(
                          text: '  /  ',
                          style: context.t.label.copyWith(color: c.ink3),
                        ),
                        TextSpan(
                          text: catName.resolve(context.lang),
                          style: context.t.label.copyWith(color: c.ink2),
                        ),
                      ],
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  FavoriteButton(productId: p.id),
                  TIconButton(icon: AppIcons.share, tooltip: l.shareWhatsapp, onPressed: () => _share(context, ref, p)),
                ],
              ),
              Expanded(
                child: _ProductBody(product: p, category: cat),
              ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> _share(BuildContext context, WidgetRef ref, ProductDetail p) async {
  final l = context.l;
  final f = context.fmt;
  final port = ref.read(settingsProvider).destPort;
  final portName = ref.read(portNamesProvider)[port] ?? port;
  final landed = p.landed?.perUnitUsd;
  await shareOnWhatsApp(
    l.shareProductText(
      p.title.resolve(f.lang),
      '${f.usd(p.tiers.first.unitPriceUsd)}/${l.unitOne(p.unit)}',
      landed == null ? '—' : f.usd(landed),
      portName,
      webUrl(f.lang, '/producto/${p.slug}'),
    ),
  );
}

/// "Contactar": oturum yoksa girişe (dönüşte bu ürüne), hata snackbar'la
/// gösterilir (çevrimdışı, tedarikçi hesabı …). Çift dokunuş [_Actions]'ta kapalı.
/// [sample]: aynı akış, sohbet yazı alanı numune taslağıyla açılır (otomatik gönderilmez).
Future<void> _contact(BuildContext context, WidgetRef ref, ProductDetail p, {bool sample = false}) async {
  final ctx = ref.read(contextProvider).value;
  if (ctx == null || !ctx.signedIn) {
    context.go('/entrar?de=${Uri.encodeComponent('/producto/${p.slug}')}');
    return;
  }
  final repo = ref.read(messagingRepositoryProvider);
  final lang = Localizations.localeOf(context).languageCode;
  final l = context.l;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final id = await repo.startConversation(p.supplier.id);
    // `ref.read(messagesProvider(id).future)` dinleyicisiz sağlayıcıda (Riverpod 3 duraklatır)
    // gecikmeli ağda hiç tamamlanmıyordu; akıştan tek okuma.
    final existing = await repo.watchMessages(id).first;
    if (!existing.any((m) => m.productId == p.id)) {
      await repo.send(
        OutgoingMessage(
          conversationId: id,
          clientId: uuidV4(),
          body: '',
          lang: lang,
          createdAt: ref.read(clockProvider)(),
          kind: MessageKind.product,
          productId: p.id,
        ),
      );
    }
    // Numune: taslak sohbette yazı alanına konur (gönderilmez); ürün iliştirme yukarıdaki gibi.
    if (context.mounted) context.go(sample ? '/mensajes/$id?producto=${p.id}&muestra=1' : '/mensajes/$id');
  } on RepoException catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(describeError(l, e))));
  }
}

class _ProductBody extends ConsumerStatefulWidget {
  const _ProductBody({required this.product, required this.category});
  final ProductDetail product;
  final Category? category;

  @override
  ConsumerState<_ProductBody> createState() => _ProductBodyState();
}

class _ProductBodyState extends ConsumerState<_ProductBody> {
  late double _qty = widget.product.moq;
  late String _port = ref.read(settingsProvider).destPort;
  LandedCost? _last;

  ProductDetail get p => widget.product;

  @override
  Widget build(BuildContext context) {
    final size = LayoutSize.of(context);
    final landed = ref.watch(landedCostProvider((p.id, _qty, _port)));
    if (landed.value != null) _last = landed.value;

    final title = _Title(product: p);
    final price = _MoqPrice(product: p, port: _port);
    final tiers = _Tiers(product: p, qty: _qty);
    final calc = _Calculator(
      product: p,
      qty: _qty,
      port: _port,
      cost: _last,
      loading: landed.isLoading,
      error: landed.hasError ? landed.error : null,
      onQty: (v) => setState(() => _qty = v < p.moq ? p.moq : v),
      onPort: (v) => setState(() => _port = v),
      stackBreakdown: size != LayoutSize.medium,
    );
    final actions = _Actions(product: p);
    final supplier = TCard(child: SupplierBadge(supplier: p.supplier));
    final packaging = _Packaging(product: p);
    final specs = _Specs(product: p);
    final desc = _Description(product: p);
    final noImage = p.images.isEmpty;
    final image = _Gallery(
      product: p,
      // Görsel yoksa telefonda ince bant; boş büyük alan bırakılmaz.
      aspect: noImage && size.isCompact ? 3 : 4 / 3,
    );
    final more = p.moreFromSupplier.isEmpty ? null : _MoreFromSupplier(product: p);

    const gap = SizedBox(height: 16);

    switch (size) {
      case LayoutSize.expanded:
        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
          children: [
            ContentWidth(
              maxWidth: 1200,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 340,
                              child: ClipRRect(borderRadius: Shape.r4, child: image),
                            ),
                            const SizedBox(width: 16),
                            Expanded(child: Column(children: [tiers, gap, desc])),
                          ],
                        ),
                        gap,
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: packaging),
                            const SizedBox(width: 16),
                            Expanded(child: specs),
                          ],
                        ),
                        gap,
                        supplier,
                        if (more != null) ...[gap, more],
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  SizedBox(
                    width: 420,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [title, const SizedBox(height: 12), price, gap, actions, gap, calc],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      case LayoutSize.medium:
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: ClipRRect(borderRadius: Shape.r4, child: image),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [title, const SizedBox(height: 10), price, gap, actions, gap, tiers],
                  ),
                ),
              ],
            ),
            gap,
            calc,
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: packaging),
                const SizedBox(width: 16),
                Expanded(child: specs),
              ],
            ),
            gap,
            desc,
            gap,
            supplier,
            if (more != null) ...[gap, more],
          ],
        );
      case LayoutSize.compact:
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  image,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        title,
                        const SizedBox(height: 10),
                        price,
                        gap,
                        tiers,
                        gap,
                        calc,
                        gap,
                        packaging,
                        gap,
                        specs,
                        gap,
                        desc,
                        gap,
                        supplier,
                        if (more != null) ...[gap, more],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _StickyActions(product: p),
          ],
        );
    }
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.title.resolve(context.lang),
          style:
              (LayoutSize.of(context).isCompact
                      ? context.t.title
                      : context.t.title.copyWith(fontSize: 22, height: 28 / 22))
                  .copyWith(color: c.ink),
        ),
        const SizedBox(height: 6),
        SupplierInline(name: product.supplier.name, verified: product.supplier.verified, slug: product.supplier.slug),
      ],
    );
  }
}

class _MoqPrice extends ConsumerWidget {
  const _MoqPrice({required this.product, required this.port});
  final ProductDetail product;
  final String port;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final f = context.fmt;
    final k = product.landed;
    final portName = ref.watch(portNamesProvider)[k?.destPort ?? port] ?? port;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PriceTag(
          fob: f.usd(product.tiers.first.unitPriceUsd),
          unit: l.unitOne(product.unit),
          fobPort: product.fobPort,
          landed: k == null ? null : f.usd(k.perUnitUsd),
          portName: portName,
          size: TagSize.lg,
        ),
        if (k != null && k.hasRange) ...[
          const SizedBox(height: 4),
          Text(
            l.landedRange(f.usd(k.perUnitUsdLow!), f.usd(k.perUnitUsdHigh!)),
            style: context.t.data.copyWith(color: context.c.ink2),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          '${l.moqLine(l.qtyUnit(f, product.moq, product.unit))} · ${l.leadTime} ${l.days(product.leadTimeDays)}',
          style: context.t.data.copyWith(color: context.c.ink2),
        ),
      ],
    );
  }
}

class _Tiers extends StatelessWidget {
  const _Tiers({required this.product, required this.qty});
  final ProductDetail product;
  final double qty;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final current = product.tierFor(qty);
    final base = product.tiers.first.unitPriceUsd;
    return TCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(l.tiersTitle, style: t.subheading.copyWith(color: c.ink)),
                ),
                Text(l.tierColPrice(l.unitOne(product.unit)), style: t.small.copyWith(color: c.ink3)),
              ],
            ),
          ),
          for (final tier in product.tiers)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: tier == current ? c.seaWash : null,
                border: Border(
                  top: BorderSide(color: c.line),
                  left: BorderSide(color: tier == current ? c.sea : Colors.transparent, width: 2),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: l.tierFrom(l.qtyUnit(f, tier.minQty, product.unit)),
                            style: t.data.copyWith(color: c.ink),
                          ),
                          if (tier == current)
                            TextSpan(
                              text: '  ${l.tierCurrent}',
                              style: t.small.copyWith(color: c.seaText),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (tier.unitPriceUsd < base)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(f.pct(-((1 - tier.unitPriceUsd / base) * 100)), style: t.small.copyWith(color: c.ok)),
                    ),
                  Text(f.usd(tier.unitPriceUsd), style: t.dataStrong.copyWith(color: c.ink, fontSize: 14)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Calculator extends ConsumerWidget {
  const _Calculator({
    required this.product,
    required this.qty,
    required this.port,
    required this.cost,
    required this.loading,
    required this.error,
    required this.onQty,
    required this.onPort,
    required this.stackBreakdown,
  });

  final ProductDetail product;
  final double qty;
  final String port;
  final LandedCost? cost;
  final bool loading;
  final Object? error;
  final ValueChanged<double> onQty;
  final ValueChanged<String> onPort;
  final bool stackBreakdown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final names = ref.watch(portNamesProvider);
    final dests = ref.watch(portsProvider).value?.where((x) => !x.isOrigin).toList() ?? const <Port>[];

    final inputs = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l.calcQty, style: t.label.copyWith(color: c.ink2)),
        const SizedBox(height: 6),
        TQtyStepper(
          value: qty,
          onChanged: onQty,
          unitLabel: qty == 1 ? l.unitOne(product.unit) : l.unitMany(product.unit),
          steps: [for (final tier in product.tiers) tier.minQty],
          min: product.moq,
          format: (v) => f.qty(v),
        ),
        const SizedBox(height: 14),
        Text(l.calcPort, style: t.label.copyWith(color: c.ink2)),
        const SizedBox(height: 6),
        if (dests.isNotEmpty)
          LayoutBuilder(
            // Dar alanda liman adı sığmazsa liman kodu (VEPBL) gösterilir.
            builder: (context, box) => TSegmented<String>(
              value: port,
              items: [for (final d in dests) d.code],
              labelOf: (code) => box.maxWidth / dests.length >= 118 ? (names[code] ?? code) : code,
              onChanged: onPort,
              expand: true,
            ),
          ),
      ],
    );

    Widget breakdown;
    if (error != null && cost == null) {
      breakdown = ErrorState(error: error!);
    } else if (cost == null) {
      breakdown = const LoadingBlock(rows: 6, padding: EdgeInsets.zero);
    } else {
      final k = cost!;
      breakdown = AnimatedOpacity(
        opacity: loading ? 0.55 : 1,
        duration: const Duration(milliseconds: 120),
        child: LandedCostBreakdown(
          cost: k,
          unit: product.unit,
          originName: names[k.originPort] ?? k.originPort,
          destName: names[k.destPort] ?? k.destPort,
          hsChapter: k.hsChapter ?? product.hsCode?.substring(0, 2),
        ),
      );
    }

    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.calcTitle, style: t.heading.copyWith(color: c.ink)),
          const SizedBox(height: 12),
          if (stackBreakdown) ...[
            inputs,
            const SizedBox(height: 16),
            breakdown,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: inputs),
                const SizedBox(width: 20),
                Expanded(flex: 6, child: breakdown),
              ],
            ),
        ],
      ),
    );
  }
}

class _Packaging extends StatelessWidget {
  const _Packaging({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final f = context.fmt;
    final p = product;
    final per40 = p.cartonCbm == null || p.cartonCbm == 0 ? null : (68 / p.cartonCbm!).floor();
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.packagingTitle, style: context.t.subheading.copyWith(color: context.c.ink)),
          const SizedBox(height: 6),
          if (p.unitsPerCarton != null) KeyValueRow(l.unitsPerCarton, l.qtyUnit(f, p.unitsPerCarton!, p.unit)),
          if (p.cartonCbm != null) KeyValueRow(l.cartonCbm, '${f.number(p.cartonCbm!, decimals: 3, trim: true)} m³'),
          if (p.cartonKg != null) KeyValueRow(l.cartonKg, '${f.number(p.cartonKg!, decimals: 1, trim: true)} kg'),
          if (per40 != null) KeyValueRow(l.cartonsPer40hc, f.number(per40)),
          if (p.hsCode != null) KeyValueRow(l.hsCode, p.hsCode!),
          KeyValueRow(l.fobPortLabel, p.fobPort),
          KeyValueRow(l.leadTime, l.days(p.leadTimeDays)),
          KeyValueRow(l.sample, p.sampleAvailable ? l.sampleYes : l.sampleNo, divider: false),
        ],
      ),
    );
  }
}

class _Specs extends StatelessWidget {
  const _Specs({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final specs = product.specs;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.specsTitle, style: context.t.subheading.copyWith(color: context.c.ink)),
          const SizedBox(height: 6),
          for (var i = 0; i < specs.length; i++)
            KeyValueRow(specs[i].key.resolve(context.lang), specs[i].value, divider: i < specs.length - 1),
        ],
      ),
    );
  }
}

class _Description extends StatelessWidget {
  const _Description({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.l.descriptionTitle, style: context.t.subheading.copyWith(color: c.ink)),
          const SizedBox(height: 6),
          Text(product.description.resolve(context.lang), style: context.t.body.copyWith(color: c.ink2, height: 1.5)),
        ],
      ),
    );
  }
}

class _Actions extends ConsumerStatefulWidget {
  const _Actions({required this.product});
  final ProductDetail product;

  @override
  ConsumerState<_Actions> createState() => _ActionsState();
}

class _ActionsState extends ConsumerState<_Actions> {
  bool _busy = false;
  bool _sampleBusy = false;

  Future<void> _run({required bool sample}) async {
    if (_busy) return; // çift dokunuş iki ürün mesajı kuyruğa almasın
    setState(() {
      _busy = true;
      _sampleBusy = sample;
    });
    try {
      await _contact(context, ref, widget.product, sample: sample);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final product = widget.product;
    final isSupplier = ref.watch(contextProvider.select((v) => v.value?.role == AccountRole.supplier));
    final showSample = product.sampleAvailable && !isSupplier;
    final contact = TButton(
      label: l.contactSupplier,
      icon: AppIcons.messages,
      expand: true,
      loading: _busy && !_sampleBusy,
      onPressed: () => _run(sample: false),
    );
    final sampleBtn = TButton(
      label: l.productSampleRequest,
      kind: TButtonKind.secondary,
      icon: AppIcons.sample,
      expand: true,
      loading: _busy && _sampleBusy,
      onPressed: () => _run(sample: true),
    );
    final whatsapp = TButton(
      label: l.whatsapp,
      kind: TButtonKind.secondary,
      icon: AppIcons.share,
      tooltip: l.shareWhatsapp,
      onPressed: () => _share(context, ref, product),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (!showSample) {
          return Row(
            children: [
              Expanded(child: contact),
              const SizedBox(width: 8),
              whatsapp,
            ],
          );
        }
        // Dar: numune düğmesi kendi satırında (sarılır); geniş: tek satır.
        if (box.maxWidth < 520) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: contact),
                  const SizedBox(width: 8),
                  whatsapp,
                ],
              ),
              const SizedBox(height: 8),
              sampleBtn,
            ],
          );
        }
        return Row(
          children: [
            Expanded(flex: 3, child: contact),
            const SizedBox(width: 8),
            Expanded(flex: 3, child: sampleBtn),
            const SizedBox(width: 8),
            whatsapp,
          ],
        );
      },
    );
  }
}

/// Telefonda altta sabit eylem çubuğu.
class _StickyActions extends ConsumerWidget {
  const _StickyActions({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: _Actions(product: product),
    );
  }
}

/// Ürün galerisi: Storage görselleri (veri tasarrufunda küçük sürüm), sayaç ve
/// CC BY / BY-SA görsellerde yazar + lisans satırı (bağlantılı).
class _Gallery extends ConsumerStatefulWidget {
  const _Gallery({required this.product, required this.aspect});
  final ProductDetail product;
  final double aspect;

  @override
  ConsumerState<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends ConsumerState<_Gallery> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final p = widget.product;
    final title = p.title.resolve(context.lang);
    final repo = ref.watch(catalogRepositoryProvider);
    final saver = ref.watch(settingsProvider.select((s) => s.dataSaver));
    if (p.images.isEmpty) return ProductImage(title: title, large: true, bordered: true, aspect: widget.aspect);
    final img = p.images[_index.clamp(0, p.images.length - 1)];
    final credit = img.credit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            ProductImage(
              title: title,
              url: repo.catalogImageUrl(saver ? img.thumbPath : img.path),
              large: true,
              bordered: true,
              aspect: 4 / 3,
            ),
            if (p.images.length > 1)
              Positioned(
                right: 8,
                bottom: 8,
                child: Row(
                  children: [
                    for (var i = 0; i < p.images.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Pressable(
                          onTap: () => setState(() => _index = i),
                          semanticLabel: l.imageCount(i + 1, p.images.length),
                          builder: (context, s) => Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: i == _index ? c.ink : c.paper.withValues(alpha: 0.9),
                              borderRadius: Shape.r2,
                              border: Border.all(color: c.line),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: context.t.small.copyWith(color: i == _index ? c.paper : c.ink),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
        if (credit != null && credit.needsAttribution && (credit.author ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Pressable(
              onTap: () {
                final url = credit.licenseUrl ?? credit.sourceUrl;
                if (url != null) unawaited(launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication));
              },
              semanticLabel: l.photoCredit(credit.author!, credit.license ?? ''),
              builder: (context, s) => Text(
                l.photoCredit(credit.author!, credit.license ?? ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.t.small.copyWith(color: c.ink3, decoration: s.hovered ? TextDecoration.underline : null),
              ),
            ),
          ),
      ],
    );
  }
}

class _MoreFromSupplier extends ConsumerWidget {
  const _MoreFromSupplier({required this.product});
  final ProductDetail product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(catalogRepositoryProvider);
    final port = product.landed?.destPort ?? ref.watch(settingsProvider).destPort;
    final portName = ref.watch(portNamesProvider)[port] ?? port;
    final items = product.moreFromSupplier;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: context.l.moreFromSupplier, count: '${items.length}'),
        SizedBox(
          height: 330,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) => SizedBox(
              width: 220,
              child: ProductCard(
                item: items[i],
                portName: portName,
                imageUrl: items[i].imagePath == null
                    ? null
                    : repo.catalogImageUrl(ImageRef.thumbOf(items[i].imagePath!)),
                cornerAction: FavoriteButton(productId: items[i].id, onCard: true),
                onTap: () => context.push('/producto/${items[i].slug}'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
