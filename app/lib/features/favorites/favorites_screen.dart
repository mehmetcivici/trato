import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/button.dart';
import '../../ui/icons.dart';
import '../../ui/pane.dart';
import '../../ui/signature/product_card.dart';
import '../../ui/states.dart';
import 'favorite_button.dart';

/// Kaydedilmiş ürünler: pazardaki ürün kartlarıyla aynı kart ve ızgara.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  static const _maxContent = 1180.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    final size = LayoutSize.of(context);
    final cards = ref.watch(favoriteProductsProvider);
    final saved = ref.watch(favoritesProvider);
    final savedError = ref.read(favoritesProvider.notifier).loadError;
    final repo = ref.watch(catalogRepositoryProvider);
    final names = ref.watch(portNamesProvider);
    final port = ref.watch(settingsProvider.select((s) => s.destPort));

    List<ProductListItem> visible(List<ProductListItem> all) => [
      for (final p in all)
        if (saved.contains(p.id)) p,
    ];

    Widget body(List<ProductListItem> all) {
      final items = visible(all);
      if (items.isEmpty) {
        return EmptyState(
          icon: AppIcons.bookmark,
          title: l.favEmpty,
          body: l.favEmptyBody,
          action: TButton(label: l.favGoMarket, kind: TButtonKind.secondary, onPressed: () => context.go('/')),
        );
      }
      return LayoutBuilder(
        builder: (context, box) {
          const gap = 12.0;
          final pad = size.isCompact ? 16.0 : 24.0;
          // Izgara ContentWidth (1180) içinde: sütun sayısı gerçek içerik genişliğinden.
          final inner = (box.maxWidth - pad * 2).clamp(0.0, _maxContent);
          final cols = ((inner + gap) / (196 + gap)).floor().clamp(2, 6);
          final rows = <Widget>[];
          for (var i = 0; i < items.length; i += cols) {
            rows.add(
              Padding(
                padding: EdgeInsets.only(bottom: gap),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var j = 0; j < cols; j++) ...[
                      if (j > 0) const SizedBox(width: gap),
                      Expanded(
                        child: i + j < items.length
                            ? ProductCard(
                                item: items[i + j],
                                portName: names[port] ?? '',
                                imageUrl: items[i + j].imagePath == null
                                    ? null
                                    : repo.catalogImageUrl(ImageRef.thumbOf(items[i + j].imagePath!)),
                                onTap: () => context.go('/producto/${items[i + j].slug}'),
                                cornerAction: FavoriteButton(productId: items[i + j].id, onCard: true),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            color: c.sea,
            backgroundColor: c.paper,
            onRefresh: () async {
              ref.invalidate(favoriteProductsProvider);
              await ref.read(favoriteProductsProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(pad),
              children: [
                ContentWidth(
                  maxWidth: _maxContent,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
                ),
              ],
            ),
          );
        },
      );
    }

    return Scaffold(
      backgroundColor: c.ground,
      body: Column(
        children: [
          PaneHeader(
            title: l.favTitle,
            // Sayı ekrandaki kartlarla aynı olsun (yayından kalkmış kayıtlar sayılmaz).
            subtitle: cards.hasValue ? l.favCount(visible(cards.value!).length) : null,
            onBack: () => context.canPop() ? context.pop() : context.go('/cuenta'),
          ),
          Expanded(
            // Kimlik akışı hatalıysa süzgeç boş küme olur: "favori yok" yerine hata göster.
            child: savedError != null
                ? ErrorState(
                    error: savedError,
                    onRetry: () {
                      ref.invalidate(favoritesProvider);
                      ref.invalidate(favoriteProductsProvider);
                    },
                  )
                : AsyncView(value: cards, onRetry: () => ref.invalidate(favoriteProductsProvider), data: body),
          ),
        ],
      ),
    );
  }
}
