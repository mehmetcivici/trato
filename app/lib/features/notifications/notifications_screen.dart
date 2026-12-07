import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../core/format.dart';
import '../../domain/notifications.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/icons.dart';
import '../../ui/pane.dart';
import '../../ui/pressable.dart';
import '../../ui/states.dart';
import 'notification_text.dart';

/// Doğrulama sonucu bildiriminin açtığı şirket profili (`features/supplier`
/// CompanyProfileScreen; tedarikçi ve alıcı için aynı rota).
const String companyProfileRoute = '/cuenta/empresa';

/// Zil: okunmamış rozeti ile. Oturum yoksa görünmez.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(accountProvider).value == null) return const SizedBox.shrink();
    final l = context.l;
    final unread = ref.watch(unreadNotificationsProvider);
    return TIconButton(
      icon: AppIcons.bell,
      tooltip: unread > 0 ? l.notifBellUnread(unread) : l.notifTitle,
      badge: unread > 0 ? CountBadge(unread) : null,
      onPressed: () => openNotifications(context),
    );
  }
}

/// Telefonda tam ekran rota; geniş ekranda gezinme çubuğunun yanında açılan panel.
void openNotifications(BuildContext context) {
  final size = LayoutSize.of(context);
  if (size.isCompact) {
    context.push('/notificaciones');
  } else {
    showNotificationsPanel(context, leftInset: size.isExpanded ? 233 : 79);
  }
}

/// Geniş ekran paneli: sol gezinmenin hemen sağında, tam yükseklik, 400 dp.
/// Açılır katman olduğu için gölgelidir; Esc ya da dışarı dokunma kapatır.
Future<void> showNotificationsPanel(BuildContext context, {required double leftInset}) {
  final router = GoRouter.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.l.notifClose,
    barrierColor: Colors.black.withValues(alpha: 0.14),
    transitionDuration: const Duration(milliseconds: 140),
    transitionBuilder: (context, anim, _, child) => FadeTransition(opacity: anim, child: child),
    pageBuilder: (dialogContext, _, _) {
      void close() => Navigator.of(dialogContext).pop();
      final c = dialogContext.c;
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: leftInset),
          child: CallbackShortcuts(
            bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
            child: Focus(
              autofocus: true,
              child: Material(
                color: c.paper,
                elevation: 8,
                shadowColor: Colors.black.withValues(alpha: 0.28),
                child: SizedBox(
                  width: 400,
                  height: double.infinity,
                  child: NotificationsView(
                    onClose: close,
                    onOpen: (route) {
                      close();
                      router.go(route);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Telefon: tam ekran sayfa (geri düğmeli).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.ground,
    body: SafeArea(
      bottom: false,
      child: NotificationsView(
        onBack: () => context.canPop() ? context.pop() : context.go('/'),
        onOpen: (route) => context.go(route),
      ),
    ),
  );
}

/// Liste içeriği (ekran ve panel ortak). [onClose] panelde, [onBack] ekranda.
class NotificationsView extends ConsumerWidget {
  const NotificationsView({super.key, required this.onOpen, this.onClose, this.onBack});
  final ValueChanged<String> onOpen;
  final VoidCallback? onClose;
  final VoidCallback? onBack;

  void _open(BuildContext context, WidgetRef ref, AppNotification n) {
    final route = notificationRoute(n, companyProfilePath: companyProfileRoute);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l;
    // İyimser: okundu hemen görünür; ağ hatası geri alır ve satır açılmaya devam eder.
    unawaited(
      ref.read(notificationReadOverlayProvider.notifier).markRead(n).catchError((Object e) {
        messenger?.showSnackBar(SnackBar(content: Text(describeError(l, e))));
      }),
    );
    if (route != null) onOpen(route);
  }

  void _markAll(BuildContext context, WidgetRef ref) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l;
    unawaited(
      ref
          .read(notificationReadOverlayProvider.notifier)
          .markAll(ref.read(notificationsProvider).value ?? const [])
          .catchError((Object e) {
            messenger?.showSnackBar(SnackBar(content: Text(describeError(l, e))));
          }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    final list = ref.watch(notificationsProvider);
    final unread = list.value?.where((n) => !n.isRead).length ?? 0;
    final now = ref.watch(clockProvider)();

    return ColoredBox(
      color: c.paper,
      child: Column(
        children: [
          PaneHeader(
            title: l.notifTitle,
            onBack: onBack,
            actions: [
              if (unread > 0)
                TButton(
                  label: l.notifMarkAll,
                  kind: TButtonKind.ghost,
                  small: true,
                  onPressed: () => _markAll(context, ref),
                ),
              if (onClose != null) TIconButton(icon: AppIcons.close, tooltip: l.notifClose, onPressed: onClose),
            ],
          ),
          Expanded(
            child: AsyncView(
              value: list,
              onRetry: () => retryNotifications(ref),
              data: (items) {
                final refresh = RefreshIndicator(
                  color: c.sea,
                  backgroundColor: c.paper,
                  onRefresh: () => ref.read(notificationRepositoryProvider).reloadNotifications(),
                  child: items.isEmpty
                      ? LayoutBuilder(
                          builder: (context, box) => ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height: box.maxHeight,
                                child: EmptyState(icon: AppIcons.bell, title: l.notifEmpty, body: l.notifEmptyBody),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const Hairline(),
                          itemBuilder: (context, i) => NotificationRow(
                            key: ValueKey(items[i].id),
                            notification: items[i],
                            now: now,
                            onTap: () => _open(context, ref, items[i]),
                          ),
                        ),
                );
                return refresh;
              },
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationRow extends StatelessWidget {
  const NotificationRow({super.key, required this.notification, required this.now, required this.onTap});
  final AppNotification notification;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final n = notification;
    final text = notificationText(l, f, n);
    final unread = !n.isRead;
    final days = Fmt.daysBetween(n.createdAt, now);
    final when = days < 7 ? l.ago(n.createdAt, now) : f.dateShort(n.createdAt);

    return Pressable(
      onTap: onTap,
      selected: unread,
      semanticLabel: '${text.title}${text.body == null ? '' : '. ${text.body}'}',
      builder: (context, s) => FocusRing(
        visible: s.focused,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          color: s.hovered ? c.hover : (unread ? c.seaWash.withValues(alpha: 0.55) : c.paper),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: unread ? c.seaWash : c.ground, borderRadius: Shape.r4),
                child: Icon(notificationIcon(n.kind), size: 18, color: unread ? c.seaText : c.ink2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodyStrong.copyWith(
                        color: c.ink,
                        fontVariations: [FontVariation('wght', unread ? 650 : 460)],
                      ),
                    ),
                    if (text.body != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        text.body!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.data.copyWith(color: c.ink2),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(when, style: t.small.copyWith(color: c.ink3)),
                  ],
                ),
              ),
              if (unread) ...[
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(key: const ValueKey('unread-dot'), width: 8, height: 8, color: c.signal),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
