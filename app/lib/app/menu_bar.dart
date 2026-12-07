import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/brand.dart';
import '../l10n/l10n.dart';
import '../state/providers.dart';
import 'shell.dart';

/// macOS menü çubuğu. Diğer platformlarda yalnız çocuğu döndürür
/// (Windows'ta menü yok; kısayollar kabukta).
class AppMenuBar extends ConsumerWidget {
  const AppMenuBar({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (defaultTargetPlatform != TargetPlatform.macOS) return child;
    final l = L10n.of(context);
    final settings = ref.watch(settingsProvider);
    // Kabuktaki ⌘1…⌘5 kısayollarıyla aynı sıra (role göre).
    final sections = sectionsFor(ref.watch(contextProvider).value?.role);
    return PlatformMenuBar(
      menus: [
        PlatformMenu(
          label: Brand.displayName,
          menus: [
            if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.about))
              const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.about),
            PlatformMenuItemGroup(
              members: [
                if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.servicesSubmenu))
                  const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.servicesSubmenu),
              ],
            ),
            PlatformMenuItemGroup(
              members: [
                if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.hide))
                  const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.hide),
                if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.hideOtherApplications))
                  const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.hideOtherApplications),
              ],
            ),
            if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.quit))
              const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.quit),
          ],
        ),
        PlatformMenu(
          label: l.menuView,
          menus: [
            PlatformMenuItemGroup(
              members: [
                PlatformMenuItem(
                  label: l.menuSearch,
                  shortcut: const SingleActivator(LogicalKeyboardKey.keyK, meta: true),
                  onSelected: () {
                    router.go('/');
                    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(searchFocusProvider).requestFocus());
                  },
                ),
              ],
            ),
            PlatformMenuItemGroup(
              members: [
                PlatformMenuItem(
                  label: l.menuToggleTheme,
                  shortcut: const SingleActivator(LogicalKeyboardKey.keyT, meta: true, shift: true),
                  onSelected: () {
                    final dark =
                        settings.themeMode == ThemeMode.dark ||
                        (settings.themeMode == ThemeMode.system &&
                            MediaQuery.platformBrightnessOf(context) == Brightness.dark);
                    ref.read(settingsProvider.notifier).setThemeMode(dark ? ThemeMode.light : ThemeMode.dark);
                  },
                ),
              ],
            ),
            if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.toggleFullScreen))
              const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.toggleFullScreen),
          ],
        ),
        PlatformMenu(
          label: l.menuGo,
          menus: [
            for (final (i, s) in sections.indexed)
              PlatformMenuItem(
                label: s.label(l),
                shortcut: SingleActivator(LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i), meta: true),
                onSelected: () => router.go(s.path),
              ),
          ],
        ),
        if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.minimizeWindow))
          PlatformMenu(
            label: l.menuWindow,
            menus: const <PlatformMenuItem>[
              PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.minimizeWindow),
              PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.zoomWindow),
            ],
          ),
      ],
      child: child,
    );
  }
}
