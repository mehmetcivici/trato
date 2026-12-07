import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/icons.dart';
import '../../ui/pressable.dart';

/// Kaydet/kaldır işareti. Durum iyimser güncellenir ([FavoritesNotifier]);
/// oturum yoksa girişe yönlendirir ve dönüşte kaydı tamamlar
/// ([PendingFavorite]).
///
/// [onCard]: kart köşesinde, görsel üzerinde (32 dp görünür kare, 44 dp
/// dokunma alanı). Aksi halde sayfa başlığında düz ikon düğmesi.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.productId, this.onCard = false});
  final String productId;
  final bool onCard;

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final l = context.l;
    if (ref.read(accountProvider).value == null) {
      ref.read(pendingFavoriteProvider.notifier).set(productId);
      final here = GoRouterState.of(context).uri.toString();
      context.go('/entrar?de=${Uri.encodeComponent(here)}');
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(favoritesProvider.notifier).toggle(productId);
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text('${l.favFailed} ${describeError(l, e)}')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    final saved = ref.watch(favoritesProvider.select((s) => s.contains(productId)));
    final label = saved ? l.favRemove : l.favAdd;
    final hit = onCard ? 44.0 : context.controlHeight;
    return Tooltip(
      message: label,
      child: Semantics(
        toggled: saved,
        child: Pressable(
          onTap: () => _toggle(context, ref),
          semanticLabel: label,
          builder: (context, s) => FocusRing(
            visible: s.focused,
            child: SizedBox(
              key: ValueKey('fav-$productId'),
              width: hit,
              height: hit,
              child: Center(
                child: onCard
                    ? Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: s.hovered ? c.seaWash : c.paper,
                          borderRadius: Shape.r4,
                          border: Border.all(color: saved ? c.sea : c.line),
                        ),
                        child: Icon(
                          saved ? AppIcons.bookmarkOn : AppIcons.bookmark,
                          size: 18,
                          color: saved ? c.seaText : c.ink2,
                        ),
                      )
                    : Container(
                        width: hit,
                        height: hit,
                        decoration: BoxDecoration(
                          color: saved ? c.seaWash : (s.hovered ? c.hover : Colors.transparent),
                          borderRadius: Shape.r4,
                        ),
                        child: Icon(
                          saved ? AppIcons.bookmarkOn : AppIcons.bookmark,
                          size: 20,
                          color: saved ? c.seaText : c.ink2,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
