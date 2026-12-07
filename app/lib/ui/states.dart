import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories.dart';
import '../l10n/errors.dart';
import '../l10n/l10n.dart';
import '../state/providers.dart';
import '../theme/theme.dart';
import 'button.dart';
import 'icons.dart';

/// Yükleniyor: ince çizgi + iskelet satırlar. Dönen çark yok.
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.rows = 3, this.padding = const EdgeInsets.all(16)});
  final int rows;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: context.l.loading,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 2, child: LinearProgressIndicator(minHeight: 2)),
            const SizedBox(height: 14),
            for (var i = 0; i < rows; i++) ...[
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: i.isEven ? 0.72 : 0.48,
                child: Container(height: 10, color: c.line.withValues(alpha: 0.6)),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

/// Boş durum: ne olduğunu ve ne yapılacağını söyler.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, this.body, this.action, this.icon = AppIcons.empty});
  final String title;
  final String? body;
  final Widget? action;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 22, color: c.ink3),
              const SizedBox(height: 10),
              Text(title, style: context.t.subheading.copyWith(color: c.ink)),
              if (body != null) ...[
                const SizedBox(height: 4),
                Text(body!, style: context.t.body.copyWith(color: c.ink2)),
              ],
              if (action != null) ...[const SizedBox(height: 14), action!],
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final offline = error is RepoException && (error as RepoException).code == 'offline';
    return EmptyState(
      icon: offline ? AppIcons.offline : AppIcons.error,
      title: l.errorTitle,
      body: error is RepoException ? describeError(l, error) : l.errorBody,
      action: onRetry == null
          ? null
          : TButton(label: l.retry, kind: TButtonKind.secondary, icon: AppIcons.refresh, onPressed: onRetry),
    );
  }
}

/// `AsyncValue` için ortak yükleniyor/hata/veri anahtarı.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.value, required this.data, this.onRetry, this.loading});
  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    return switch (value) {
      AsyncData(:final value) => data(value),
      AsyncError(:final error) => ErrorState(error: error, onRetry: onRetry),
      _ => loading ?? const LoadingBlock(),
    };
  }
}

/// Bağlantı şeridi: çevrimdışıyken kuyruktaki mesaj sayısıyla; bağlantı
/// gelince kuyruğun boşaldığını gösterir ("Se enviaron 3 mensajes") ve kısa
/// süre sonra kapanır. Durum gerçek bağlantı sinyalinden gelir (Supabase
/// istek başarısızlığı + Realtime kanal durumu; bkz. `SupabaseBackend._call`).
class OfflineBanner extends ConsumerStatefulWidget {
  const OfflineBanner({super.key, this.restoredFor = const Duration(seconds: 3)});

  /// Kuyruk boşaldıktan sonra "geri geldi" şeridinin ekranda kalma süresi.
  final Duration restoredFor;

  @override
  ConsumerState<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends ConsumerState<OfflineBanner> {
  bool _wasOffline = false;
  bool _restored = false;
  int _peak = 0;
  Timer? _hide;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(widget.restoredFor, () {
      if (mounted) setState(() => _restored = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(onlineProvider).value ?? true;
    final queued = ref.watch(outboxCountProvider).value ?? 0;

    ref.listen(onlineProvider, (prev, next) {
      final on = next.value ?? true;
      if (!on) {
        _hide?.cancel();
        setState(() {
          _wasOffline = true;
          _restored = false;
          _peak = ref.read(outboxCountProvider).value ?? 0;
        });
      } else if (_wasOffline) {
        setState(() {
          _wasOffline = false;
          _restored = true;
        });
        if ((ref.read(outboxCountProvider).value ?? 0) == 0) _scheduleHide();
      }
    });
    ref.listen(outboxCountProvider, (prev, next) {
      final n = next.value ?? 0;
      if (!(ref.read(onlineProvider).value ?? true)) {
        if (n > _peak) setState(() => _peak = n);
      } else if (_restored && n == 0) {
        _scheduleHide();
      }
    });

    final Widget child = !online
        ? OfflineStrip(queued: queued)
        : (_restored ? ReconnectStrip(pending: queued, sent: _peak) : const SizedBox(width: double.infinity));
    return AnimatedSize(duration: const Duration(milliseconds: 180), alignment: Alignment.topCenter, child: child);
  }
}

/// "Bağlantı geri geldi" şeridi: kuyrukta mesaj varsa gönderiliyor, boşaldıysa kaç mesajın gittiği.
class ReconnectStrip extends StatelessWidget {
  const ReconnectStrip({super.key, this.pending = 0, this.sent = 0});
  final int pending;
  final int sent;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final text = pending > 0 ? l.netSending(pending) : (sent > 0 ? l.netSent(sent) : l.netRestored);
    return Container(
      key: const ValueKey('reconnect-strip'),
      width: double.infinity,
      color: c.sea,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: Semantics(
        liveRegion: true,
        child: Row(
          children: [
            Icon(pending > 0 ? AppIcons.queued : AppIcons.check, size: 16, color: c.onSea),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                pending > 0 || sent > 0 ? '${l.netRestored} · $text' : text,
                style: context.t.label.copyWith(color: c.onSea),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Şeridin kendisi (galeride durağan gösterim için ayrı).
class OfflineStrip extends StatelessWidget {
  const OfflineStrip({super.key, this.queued = 0});
  final int queued;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    return Container(
      width: double.infinity,
      color: c.ink,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: Semantics(
        liveRegion: true,
        child: Row(
          children: [
            Icon(AppIcons.offline, size: 16, color: c.tag),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l.offlineBanner,
                style: context.t.label.copyWith(color: c.paper),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (queued > 0) Text(l.offlineQueued(queued), style: context.t.label.copyWith(color: c.tag)),
          ],
        ),
      ),
    );
  }
}
