import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../data/repositories.dart';
import '../../domain/catalog_admin.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/icons.dart';
import '../../ui/pane.dart';
import '../../ui/signature/product_card.dart';
import '../../ui/signature/supplier_badge.dart';
import '../../ui/states.dart';
import 'catalog_providers.dart';

/// Halka açık tedarikçi vitrini (`/proveedores/:slug`, oturumsuz açılır):
/// `supplier_directory` + aktif ürünleri (`list_products(p_supplier)`) +
/// `supplier_reviews`. "Contactar" yalnız alıcıda konuşma açar; oturumsuzda
/// girişe yollar; tedarikçide gösterilmez.
class StorefrontScreen extends ConsumerWidget {
  const StorefrontScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final value = ref.watch(supplierBySlugProvider(slug));
    return ColoredBox(
      color: c.ground,
      child: Column(
        children: [
          PaneHeader(
            title: value.value?.name ?? context.l.supplierStorefront,
            subtitle: context.l.supplierStorefront,
            onBack: () => context.canPop() ? context.pop() : context.go('/'),
          ),
          Expanded(
            child: AsyncView(
              value: value,
              onRetry: () => ref.invalidate(supplierBySlugProvider(slug)),
              data: (s) => s == null ? EmptyState(title: context.l.notFound) : _Storefront(supplier: s),
            ),
          ),
        ],
      ),
    );
  }
}

class _Storefront extends ConsumerWidget {
  const _Storefront({required this.supplier});
  final SupplierProfile supplier;

  Future<void> _contact(BuildContext context, WidgetRef ref) async {
    final ctx = ref.read(contextProvider).value;
    if (ctx == null || !ctx.signedIn) {
      context.go('/entrar?de=${Uri.encodeComponent('/proveedores/${supplier.slug}')}');
      return;
    }
    try {
      final id = await ref.read(messagingRepositoryProvider).startConversation(supplier.id);
      if (context.mounted) context.go('/mensajes/$id');
    } on RepoException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(context.l, e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final size = LayoutSize.of(context);
    final s = supplier.summary;
    final role = ref.watch(contextProvider).value?.role;
    final port = ref.watch(settingsProvider).destPort;
    final portName = ref.watch(portNamesProvider)[port] ?? port;
    final query = ProductQuery(supplierId: supplier.id, destPort: port, sort: ProductSort.newest);
    final products = ref.watch(productsProvider(query));
    final reviews = ref.watch(supplierReviewsProvider(supplier.id));
    final about = supplier.about.resolve(context.lang);
    final aboutLang = LocalizedText.fallbackOrder(context.lang)
        .firstWhere((x) => (supplier.about.values[x] ?? '').trim().isNotEmpty, orElse: () => context.lang);

    // Yanıt süresi, ihracat yılı ve çalışan sayısı üstteki SupplierBadge satırında;
    // burada yalnız rozette olmayanlar (tekrar yok).
    final facts = <(String, String)>[
      if (s.foundedYear != null) (l.supplierFactFounded, '${s.foundedYear}'),
      if (s.mainPort != null) (l.supplierFactPort, ref.watch(portNamesProvider)[s.mainPort] ?? s.mainPort!),
      (l.supplierFactProducts, '${supplier.productCount}'),
      if (supplier.minLeadTimeDays != null) (l.supplierFactLead, l.days(supplier.minLeadTimeDays!)),
    ];

    final header = TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SupplierBadge(supplier: s, link: false),
          if (about.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(about, style: t.body.copyWith(color: c.ink)),
            if (aboutLang != context.lang)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l.supplierAboutOriginal(aboutLang.toUpperCase()), style: t.small.copyWith(color: c.ink3)),
              ),
          ],
          const SizedBox(height: 12),
          for (final (i, fact) in facts.indexed) KeyValueRow(fact.$1, fact.$2, divider: i < facts.length - 1),
          if (supplier.website != null) ...[
            const SizedBox(height: 6),
            Text(supplier.website!, style: t.data.copyWith(color: c.ink2)),
          ],
          if (role != AccountRole.supplier) ...[
            const SizedBox(height: 14),
            TButton(
              label: l.supplierContact,
              icon: AppIcons.messages,
              expand: size.isCompact,
              onPressed: () => _contact(context, ref),
            ),
          ],
        ],
      ),
    );

    final reviewsBlock = AsyncView(
      value: reviews,
      loading: const LoadingBlock(rows: 2),
      data: (list) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: l.supplierReviewsTitle,
            count: '${s.ratingCount}',
            subtitle: s.ratingAvg == null
                ? l.noRatings
                : l.ratingLine(f.number(s.ratingAvg!, decimals: 1), s.ratingCount),
          ),
          if (list.isEmpty)
            Text(l.supplierReviewsEmpty, style: t.data.copyWith(color: c.ink3))
          else
            TCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  for (final (i, r) in list.indexed)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: i == list.length - 1
                          ? null
                          : BoxDecoration(
                              border: Border(bottom: BorderSide(color: c.line)),
                            ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              for (var k = 0; k < 5; k++)
                                Icon(AppIcons.star, size: 13, color: k < r.rating ? c.tagDeep : c.line),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  [
                                    if (r.buyerRegion != null) r.buyerRegion!,
                                    f.date(r.createdAt.toLocal()),
                                  ].join(' · '),
                                  style: t.small.copyWith(color: c.ink3),
                                ),
                              ),
                            ],
                          ),
                          if (r.comment.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(r.comment, style: t.body.copyWith(color: c.ink)),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );

    final productsBlock = AsyncView(
      value: products,
      onRetry: () => ref.invalidate(productsProvider(query)),
      data: (fresh) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: l.supplierProductsTitle,
            count: '${fresh.value.total}',
            subtitle: '${l.destPortLabel} $portName',
          ),
          if (fresh.value.items.isEmpty)
            Text(l.supplierProductsEmpty, style: t.data.copyWith(color: c.ink3))
          else
            LayoutBuilder(
              builder: (context, box) {
                const gap = 12.0;
                final cols = ((box.maxWidth + gap) / (196 + gap)).floor().clamp(2, 4);
                final w = (box.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final p in fresh.value.items)
                      SizedBox(
                        width: w,
                        child: ProductCard(
                          item: p,
                          portName: portName,
                          imageUrl: p.imagePath == null
                              ? null
                              : ref.read(catalogRepositoryProvider).catalogImageUrl(ImageRef.thumbOf(p.imagePath!)),
                          onTap: () => context.push('/producto/${p.slug}'),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );

    final pad = size.isCompact ? 16.0 : 24.0;
    if (size.isCompact) {
      return ListView(
        padding: EdgeInsets.all(pad),
        children: [header, const SizedBox(height: 20), productsBlock, const SizedBox(height: 20), reviewsBlock],
      );
    }
    return SingleChildScrollView(
      padding: EdgeInsets.all(pad),
      child: ContentWidth(
        maxWidth: 1240,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: size.isExpanded ? 360 : 300,
              child: Column(children: [header, const SizedBox(height: 20), reviewsBlock]),
            ),
            const SizedBox(width: 24),
            Expanded(child: productsBlock),
          ],
        ),
      ),
    );
  }
}
