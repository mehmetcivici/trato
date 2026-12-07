import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../config/env.dart';
import '../../core/format.dart';
import '../../data/fixture/fixture_backend.dart';
import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/dialog.dart';
import '../../ui/field.dart';
import '../../ui/icons.dart';
import '../../ui/net_image.dart';
import '../../ui/pane.dart';
import '../../ui/pressable.dart';
import '../../ui/signature/supplier_badge.dart';
import '../../ui/states.dart';
import '../notifications/notifications_screen.dart';
import 'account_forms.dart';

/// Görsel önbelleği: kullanılan bayt ve sınır. Disk yoksa (test, demo) null.
final imageCacheUsageProvider = FutureProvider.autoDispose<(int used, int limit)?>((ref) async {
  try {
    final s = await DiskCachedImage.store();
    return (await s.size(), s.maxBytes);
  } catch (_) {
    return null;
  }
});

String formatBytes(int bytes, Fmt f) {
  const mb = 1024 * 1024;
  if (bytes < 1024 * 100) return '${f.number(bytes / 1024, decimals: 0)} KB';
  if (bytes < mb * 1024) return '${f.number(bytes / mb, decimals: 1)} MB';
  return '${f.number(bytes / (mb * 1024), decimals: 2)} GB';
}

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  /// Dil: yerelde anında uygulanır, hesaba yazılır (oturum varsa). Yazım
  /// başarısızsa yerel seçim kalır ve kullanıcıya söylenir.
  Future<void> _setLocale(BuildContext context, WidgetRef ref, String code) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final notice = lookupL10n(Locale(code)).acctSyncFailed;
    unawaited(ref.read(settingsProvider.notifier).setLocale(code));
    if (ref.read(accountProvider).value == null) return;
    try {
      await ref.read(profileRepositoryProvider).saveLocale(code);
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  Future<void> _setDataSaver(BuildContext context, WidgetRef ref, bool value) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final notice = context.l.acctSyncFailed;
    unawaited(ref.read(settingsProvider.notifier).setDataSaver(value));
    if (ref.read(accountProvider).value == null) return;
    try {
      await ref.read(profileRepositoryProvider).saveDataSaver(value);
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l;
    final f = context.fmt;
    final store = await DiskCachedImage.store();
    final freed = await store.clear();
    PaintingBinding.instance.imageCache.clear();
    ref.invalidate(imageCacheUsageProvider);
    messenger?.showSnackBar(SnackBar(content: Text(l.acctCacheCleared(formatBytes(freed, f)))));
  }

  /// Çıkış bu cihazdaki gönderilmemiş/başarısız mesajları siler: varsa önce onay iste (inceleme D8).
  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final box = ref.read(backendProvider).outbox;
    final unsent = box.pending.length + box.failed.length;
    if (unsent > 0) {
      final l = context.l;
      final ok = await confirmDialog(
        context,
        title: l.acctSignOutPendingTitle,
        body: l.acctSignOutPendingBody(unsent),
        confirmLabel: l.signOut,
        danger: true,
      );
      if (!ok) return;
    }
    await ref.read(authRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final size = LayoutSize.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final names = ref.watch(portNamesProvider);
    final dests =
        ref.watch(portsProvider).value?.where((p) => !p.isOrigin).map((p) => p.code).toList() ?? const <String>[];
    final online = ref.watch(onlineProvider).value ?? true;
    final orders = ref.watch(ordersProvider).value ?? const <Order>[];
    final active = orders.where((o) => o.status != OrderStatus.delivered && o.status != OrderStatus.cancelled).length;
    final isDemo = ref.watch(backendProvider).isDemo;
    final signedIn = ref.watch(accountProvider).value != null;
    final favCount = ref.watch(favoritesProvider).length;
    final unread = ref.watch(unreadNotificationsProvider);
    final cache = ref.watch(imageCacheUsageProvider).value;

    final identity = AsyncView(
      value: ref.watch(accountProvider),
      data: (a) {
        if (a == null) return const SizedBox.shrink();
        return TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Monogram(a.companyName, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.companyName, style: t.heading.copyWith(color: c.ink)),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 10,
                          children: [
                            Text(l.roleName(a.role.wire), style: t.data.copyWith(color: c.ink2)),
                            VerificationMark(a.companyVerification),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              KeyValueRow(l.locationLabel, [a.city, a.region].whereType<String>().join(', ')),
              if (a.mainPort != null) KeyValueRow(l.defaultPort, '${names[a.mainPort] ?? a.mainPort} · ${a.mainPort}'),
              KeyValueRow(l.profileTitle, a.fullName),
              if (a.email != null) KeyValueRow(l.emailLabel, a.email!),
              if (a.phone != null) KeyValueRow(l.acctPhone, a.phone!),
              if (a.whatsapp != null) KeyValueRow(l.acctWhatsapp, a.whatsapp!),
              KeyValueRow(l.navOrders, l.ordersSummary(active), divider: false),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: TButton(
                  label: l.acctEditProfile,
                  kind: TButtonKind.secondary,
                  small: true,
                  icon: AppIcons.edit,
                  onPressed: () => showSheetOrDialog<void>(
                    context,
                    title: l.acctEditProfile,
                    builder: (ctx) => ProfileForm(account: a, onDone: () => Navigator.of(ctx).pop()),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    final lists = !signedIn
        ? null
        : TCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.acctShortcuts, style: t.subheading.copyWith(color: c.ink)),
                _NavRow(
                  icon: AppIcons.bookmark,
                  label: l.favTitle,
                  trailing: favCount > 0 ? Text('$favCount', style: t.data.copyWith(color: c.ink2)) : null,
                  onTap: () => context.go('/cuenta/favoritos'),
                ),
                _NavRow(
                  icon: AppIcons.bell,
                  label: l.notifTitle,
                  trailing: unread > 0 ? CountBadge(unread) : null,
                  divider: false,
                  onTap: () => openNotifications(context),
                ),
              ],
            ),
          );

    final prefs = TCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.preferencesTitle, style: t.subheading.copyWith(color: c.ink)),
          SettingRow(
            title: l.language,
            control: TSegmented<String>(
              value: settings.localeCode ?? context.lang,
              items: const ['es', 'tr', 'en'],
              labelOf: (code) => languageEndonyms[code]!,
              onChanged: (code) => unawaited(_setLocale(context, ref, code)),
            ),
          ),
          SettingRow(
            title: l.theme,
            control: TSegmented<ThemeMode>(
              value: settings.themeMode,
              items: ThemeMode.values,
              labelOf: (m) => switch (m) {
                ThemeMode.system => l.themeSystem,
                ThemeMode.light => l.themeLight,
                ThemeMode.dark => l.themeDark,
              },
              onChanged: notifier.setThemeMode,
            ),
          ),
          if (dests.isNotEmpty)
            SettingRow(
              title: l.defaultPort,
              control: TSelect<String>(
                value: settings.destPort,
                items: dests,
                labelOf: (code) => names[code] ?? code,
                detailOf: (code) => code,
                onChanged: notifier.setDestPort,
              ),
            ),
          SettingRow(
            title: l.dataSaver,
            body: l.dataSaverBody,
            divider: false,
            control: TToggle(
              value: settings.dataSaver,
              onChanged: (v) => unawaited(_setDataSaver(context, ref, v)),
              semanticLabel: l.dataSaver,
            ),
          ),
        ],
      ),
    );

    final security = !signedIn
        ? null
        : TCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.acctSecurity, style: t.subheading.copyWith(color: c.ink)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TButton(
                      label: l.acctChangePassword,
                      kind: TButtonKind.secondary,
                      icon: AppIcons.lock,
                      onPressed: () => showSheetOrDialog<void>(
                        context,
                        title: l.acctChangePassword,
                        builder: (ctx) => PasswordForm(onDone: () => Navigator.of(ctx).pop()),
                      ),
                    ),
                    TButton(label: l.signOut, kind: TButtonKind.danger, onPressed: () => _signOut(context, ref)),
                  ],
                ),
              ],
            ),
          );

    final storage = cache == null
        ? null
        : TCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.acctStorage, style: t.subheading.copyWith(color: c.ink)),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.acctImageCache, style: t.bodyStrong.copyWith(color: c.ink)),
                          Text(
                            l.acctImageCacheBody(formatBytes(cache.$1, f), formatBytes(cache.$2, f)),
                            style: t.data.copyWith(color: c.ink2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    TButton(
                      label: l.acctClearCache,
                      kind: TButtonKind.secondary,
                      small: true,
                      onPressed: cache.$1 == 0 ? null : () => unawaited(_clearCache(context, ref)),
                    ),
                  ],
                ),
              ],
            ),
          );

    final about = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '${l.acctAbout} · ${l.acctVersion(Env.appVersion)}',
        key: const ValueKey('app-version'),
        style: t.small.copyWith(color: c.ink3),
      ),
    );

    final demo = !isDemo
        ? null
        : TCard(
            color: c.seaWash,
            borderColor: c.seaWash,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.info, size: 18, color: c.seaText),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.demoTitle, style: t.subheading.copyWith(color: c.ink)),
                      const SizedBox(height: 2),
                      Text(l.demoBody, style: t.data.copyWith(color: c.ink2)),
                    ],
                  ),
                ),
              ],
            ),
          );

    final dev = !kDebugMode
        ? null
        : TCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.developerTitle, style: t.subheading.copyWith(color: c.ink)),
                if (isDemo)
                  SettingRow(
                    title: l.simulateOffline,
                    control: TToggle(
                      value: !online,
                      semanticLabel: l.simulateOffline,
                      onChanged: (v) {
                        final b = ref.read(backendProvider);
                        if (b is FixtureBackend) unawaited(b.setOnline(!v));
                      },
                    ),
                  ),
                SettingRow(
                  title: l.componentGallery,
                  divider: false,
                  control: TButton(
                    label: '/dev/galeria',
                    kind: TButtonKind.secondary,
                    small: true,
                    trailingIcon: AppIcons.chevron,
                    onPressed: () => context.push('/dev/galeria'),
                  ),
                ),
              ],
            ),
          );

    const gap = SizedBox(height: 14);
    List<Widget> stack(List<Widget?> items) => [
      for (final w in items)
        if (w != null) ...[w, gap],
    ]..removeLast();

    // Telefon: tek sütun. Tablet: iki eşit sütun (kimlik+listeler+güvenlik | tercihler+depolama).
    // Masaüstü: kimlik sütunu daha geniş, tercihler yanında; menü çubuğu zaten solda.
    final left = [identity, lists, security];
    final right = [prefs, storage, demo, dev];
    final Widget content;
    if (size.isCompact) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...stack([identity, lists, prefs, security, storage, demo, dev]),
          gap,
          about,
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: size.isExpanded ? 11 : 10,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: stack(left)),
              ),
              SizedBox(width: size.isExpanded ? 20 : 16),
              Expanded(
                flex: size.isExpanded ? 9 : 10,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: stack(right)),
              ),
            ],
          ),
          gap,
          about,
        ],
      );
    }

    return ColoredBox(
      color: c.ground,
      child: Column(
        children: [
          PaneHeader(title: l.accountTitle),
          Expanded(
            child: ListView(
              padding: EdgeInsets.all(size.isCompact ? 16 : 24),
              children: [ContentWidth(maxWidth: size.isExpanded ? 1040 : 820, child: content)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste satırı: simge, ad, sağda sayı/rozet ve ok; ≥44 dp.
class _NavRow extends StatelessWidget {
  const _NavRow({required this.icon, required this.label, required this.onTap, this.trailing, this.divider = true});
  final IconData icon;
  final String label;
  final Widget? trailing;
  final VoidCallback onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (context, s) => FocusRing(
        visible: s.focused,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: s.hovered ? c.hover : null,
            border: divider ? Border(bottom: BorderSide(color: c.line)) : null,
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: c.ink2),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, style: context.t.bodyStrong.copyWith(color: c.ink)),
              ),
              if (trailing != null) ...[trailing!, const SizedBox(width: 8)],
              Icon(AppIcons.chevron, size: 18, color: c.ink3),
            ],
          ),
        ),
      ),
    );
  }
}
