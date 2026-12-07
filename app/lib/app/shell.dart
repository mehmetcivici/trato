import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/models.dart';
import '../features/notifications/notifications_screen.dart';
import '../l10n/l10n.dart';
import '../state/providers.dart';
import '../theme/theme.dart';
import '../ui/basics.dart';
import '../ui/icons.dart';
import '../ui/pane.dart';
import '../ui/pressable.dart';
import '../ui/signature/tag_shape.dart';
import '../ui/states.dart';
import 'breakpoints.dart';

/// Kabuk dalları (StatefulShellRoute sırası).
enum Section {
  market(AppIcons.market),
  rfqs(AppIcons.rfqs),
  messages(AppIcons.messages),
  orders(AppIcons.orders),
  account(AppIcons.account),

  /// Tedarikçi: kendi kataloğu (dal sırası sabit kalsın diye sonda).
  myProducts(AppIcons.myProducts);

  const Section(this.icon);
  final IconData icon;

  String label(L10n l) => switch (this) {
    market => l.navMarket,
    rfqs => l.navRfqs,
    messages => l.navMessages,
    orders => l.navOrders,
    account => l.navAccount,
    myProducts => l.navMyProducts,
  };

  /// Dalın kök yolu.
  String get path => switch (this) {
    market => '/',
    rfqs => '/solicitudes',
    messages => '/mensajes',
    orders => '/pedidos',
    account => '/cuenta',
    myProducts => '/mis-productos',
  };
}

/// Role göre gezinme ögeleri; üç kırılımda (alt çubuk, ray, yan menü) aynı beş
/// öge (web ile aynı). Tedarikçi: Mis productos, Solicitudes, Mensajes,
/// Pedidos, Cuenta. Alıcı ve oturumsuz: pazar düzeni.
List<Section> sectionsFor(AccountRole? role) => role == AccountRole.supplier
    ? const [Section.myProducts, Section.rfqs, Section.messages, Section.orders, Section.account]
    : const [Section.market, Section.rfqs, Section.messages, Section.orders, Section.account];

class SearchIntent extends Intent {
  const SearchIntent();
}

class GoSectionIntent extends Intent {
  const GoSectionIntent(this.section);
  final Section section;
}

/// Uyarlanır kabuk: tek kod, üç düzen. Dalların durumu korunur
/// (`StatefulShellRoute.indexedStack`).
class AdaptiveShell extends ConsumerWidget {
  const AdaptiveShell({super.key, required this.shell, required this.state});

  final StatefulNavigationShell shell;
  final GoRouterState state;

  void _go(Section s) => shell.goBranch(s.index, initialLocation: s.index == shell.currentIndex);

  static void focusSearch(WidgetRef ref, StatefulNavigationShell shell) {
    shell.goBranch(Section.market.index);
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(searchFocusProvider).requestFocus());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = LayoutSize.of(context);
    final current = Section.values[shell.currentIndex];
    final role = ref.watch(contextProvider).value?.role;
    final signedIn = ref.watch(contextProvider).value?.account != null;
    final sections = sectionsFor(role);
    final unread = ref.watch(unreadProvider);
    final activeOrders = !signedIn
        ? 0
        : ref
                  .watch(ordersProvider)
                  .value
                  ?.where((o) => o.status != OrderStatus.delivered && o.status != OrderStatus.cancelled)
                  .length ??
              0;
    final badges = {Section.messages: unread};

    final body = Column(
      children: [
        const OfflineBanner(),
        Expanded(child: shell),
      ],
    );

    final shortcuts = <ShortcutActivator, Intent>{
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true): const SearchIntent(),
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): const SearchIntent(),
      for (var i = 0; i < sections.length; i++) ...{
        SingleActivator(LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i), meta: true): GoSectionIntent(
          sections[i],
        ),
        SingleActivator(LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i), control: true): GoSectionIntent(
          sections[i],
        ),
      },
    };

    Widget layout;
    switch (size) {
      case LayoutSize.compact:
        final inChat = state.fullPath?.startsWith('/mensajes/:id') ?? false;
        layout = Scaffold(
          body: SafeArea(
            bottom: false,
            // Kök ekran başlıklarına bildirim zili eklenir (geri düğmeli başlıklara değil).
            child: signedIn ? HeaderExtras(trailing: const NotificationBell(), child: body) : body,
          ),
          bottomNavigationBar: inChat
              ? null
              : _BottomBar(sections: sections, current: current, badges: badges, onSelect: _go),
        );
      case LayoutSize.medium:
        layout = Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                _Rail(sections: sections, current: current, badges: badges, onSelect: _go),
                const Hairline(vertical: true),
                Expanded(child: body),
              ],
            ),
          ),
        );
      case LayoutSize.expanded:
        layout = Scaffold(
          body: Row(
            children: [
              _Sidebar(
                sections: sections,
                current: current,
                badges: badges,
                activeOrders: activeOrders,
                onSelect: _go,
                onFavorites: state.uri.path.startsWith('/cuenta/favoritos'),
              ),
              const Hairline(vertical: true),
              Expanded(child: body),
            ],
          ),
        );
    }

    return Shortcuts(
      shortcuts: shortcuts,
      child: Actions(
        actions: {
          SearchIntent: CallbackAction<SearchIntent>(
            onInvoke: (_) {
              focusSearch(ref, shell);
              return null;
            },
          ),
          GoSectionIntent: CallbackAction<GoSectionIntent>(
            onInvoke: (i) {
              _go(i.section);
              return null;
            },
          ),
        },
        child: Focus(autofocus: true, child: layout),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.sections, required this.current, required this.badges, required this.onSelect});
  final List<Section> sections;
  final Section current;
  final Map<Section, int> badges;
  final ValueChanged<Section> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    return Container(
      key: const ValueKey('nav-bottom'),
      decoration: BoxDecoration(
        color: c.paper,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              for (final s in sections)
                Expanded(
                  child: Pressable(
                    onTap: () => onSelect(s),
                    selected: s == current,
                    semanticLabel: s.label(l),
                    builder: (context, st) {
                      final on = s == current;
                      final color = on ? c.seaText : c.ink2;
                      return Container(
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: on ? c.sea : Colors.transparent, width: 2)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(s.icon, size: 22, color: color),
                                if ((badges[s] ?? 0) > 0)
                                  Positioned(right: -10, top: -6, child: CountBadge(badges[s]!)),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              s.label(l),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.t.small.copyWith(
                                color: color,
                                fontVariations: on
                                    ? const [FontVariation('wght', 640), FontVariation('wdth', 84)]
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.sections, required this.current, required this.badges, required this.onSelect});
  final List<Section> sections;
  final Section current;
  final Map<Section, int> badges;
  final ValueChanged<Section> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    Widget item(Section s) {
      final on = s == current;
      return Tooltip(
        message: s.label(l),
        preferBelow: false,
        child: Pressable(
          onTap: () => onSelect(s),
          selected: on,
          semanticLabel: s.label(l),
          builder: (context, st) => FocusRing(
            visible: st.focused,
            child: Container(
              width: 76,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: on ? c.seaWash : (st.hovered ? c.hover : Colors.transparent),
                border: Border(left: BorderSide(color: on ? c.sea : Colors.transparent, width: 2)),
              ),
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(s.icon, size: 22, color: on ? c.seaText : c.ink2),
                      if ((badges[s] ?? 0) > 0) Positioned(right: -10, top: -6, child: CountBadge(badges[s]!)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.label(l),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.t.small.copyWith(color: on ? c.seaText : c.ink2),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey('nav-rail'),
      width: 78,
      color: c.paper,
      child: Column(
        children: [
          const SizedBox(height: 16),
          const Logo(height: 20, showWordmark: false),
          const SizedBox(height: 10),
          const NotificationBell(),
          const SizedBox(height: 10),
          for (final s in sections.where((s) => s != Section.account)) item(s),
          const Spacer(),
          item(Section.account),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({
    required this.sections,
    required this.current,
    required this.badges,
    required this.activeOrders,
    required this.onSelect,
    this.onFavorites = false,
  });
  final List<Section> sections;
  final Section current;
  final Map<Section, int> badges;
  final int activeOrders;
  final ValueChanged<Section> onSelect;

  /// `/cuenta/favoritos` açık: "Favoritos" satırı seçili, "Cuenta" değil.
  final bool onFavorites;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    final f = context.fmt;
    final account = ref.watch(accountProvider).value;
    final fx = ref.watch(fxProvider).value;

    Widget item(Section s, {String? trailing}) {
      final on = s == current;
      return Pressable(
        onTap: () => onSelect(s),
        selected: on,
        semanticLabel: s.label(l),
        builder: (context, st) => FocusRing(
          visible: st.focused,
          child: Container(
            height: 36,
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: on ? c.seaWash : (st.hovered ? c.hover : Colors.transparent),
              borderRadius: Shape.r4,
            ),
            child: Row(
              children: [
                Icon(s.icon, size: 18, color: on ? c.seaText : c.ink2),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.label(l),
                    style: context.t.body.copyWith(
                      color: on ? c.seaText : c.ink,
                      fontVariations: on ? const [FontVariation('wght', 600), FontVariation('wdth', 100)] : null,
                    ),
                  ),
                ),
                if ((badges[s] ?? 0) > 0)
                  CountBadge(badges[s]!)
                else if (trailing != null)
                  Text(trailing, style: context.t.small.copyWith(color: c.ink3)),
                if (context.isPointerPlatform && badges[s] == null && trailing == null)
                  ShortcutHint(
                    '${sections.indexOf(s) + 1}',
                    boxed: false,
                    color: st.hovered ? c.ink3 : Colors.transparent,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    Widget favoritesItem() => Pressable(
      onTap: () => context.go('/cuenta/favoritos'),
      selected: onFavorites,
      semanticLabel: l.favTitle,
      builder: (context, st) => FocusRing(
        visible: st.focused,
        child: Container(
          height: 36,
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: onFavorites ? c.seaWash : (st.hovered ? c.hover : Colors.transparent),
            borderRadius: Shape.r4,
          ),
          child: Row(
            children: [
              Icon(AppIcons.bookmark, size: 18, color: onFavorites ? c.seaText : c.ink2),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l.favTitle,
                  style: context.t.body.copyWith(
                    color: onFavorites ? c.seaText : c.ink,
                    fontVariations: onFavorites ? const [FontVariation('wght', 600), FontVariation('wdth', 100)] : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Container(
      key: const ValueKey('nav-sidebar'),
      width: 232,
      color: c.paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
            child: Row(children: [const Logo(height: 22), const Spacer(), const NotificationBell()]),
          ),
          for (final s in sections.where((s) => s != Section.account))
            item(s, trailing: s == Section.orders && activeOrders > 0 ? '$activeOrders' : null),
          if (account != null) favoritesItem(),
          const Spacer(),
          if (fx != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.fxLine(f.number(fx.rate, decimals: 2)), style: context.t.dataStrong.copyWith(color: c.ink)),
                  Text(l.fxUpdated(f.dateTime(fx.fetchedAt)), style: context.t.small.copyWith(color: c.ink3)),
                ],
              ),
            ),
          const Hairline(),
          Pressable(
            onTap: () => onSelect(Section.account),
            selected: current == Section.account && !onFavorites,
            semanticLabel: l.navAccount,
            builder: (context, st) => Container(
              color: current == Section.account && !onFavorites
                  ? c.seaWash
                  : (st.hovered ? c.hover : Colors.transparent),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Row(
                children: [
                  if (account == null)
                    Icon(AppIcons.account, size: 20, color: c.ink2)
                  else
                    Monogram(account.companyName, size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account?.fullName ?? l.authSignIn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.t.label.copyWith(color: c.ink, fontSize: 13),
                        ),
                        Text(
                          account?.companyName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.t.small.copyWith(color: c.ink2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
