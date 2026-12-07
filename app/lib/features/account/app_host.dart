import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models.dart';
import '../../state/providers.dart';
import '../../ui/net_image.dart';

/// Uygulama genelinde arka plan işleri (arayüzsüz):
///
/// * Ön plana dönünce oturum yenileme + sayaç/liste tazeleme
///   ([AccountRepository.onResume]); art arda dönüşler [resumeGap] ile birleşir.
/// * Girişte hesabın dilini ve veri tasarrufu tercihini yerel ayara alır
///   (profil → cihaz; profil başına bir kez).
/// * Bekleyen favoriyi (girişsiz dokunuş) girişten sonra tamamlayan
///   [favoritesProvider]'ı canlı tutar.
/// * Açılışta görsel disk önbelleğini 150 MB sınırına kırpar.
class AppHost extends ConsumerStatefulWidget {
  const AppHost({super.key, required this.child, this.resumeGap = const Duration(seconds: 5)});
  final Widget child;
  final Duration resumeGap;

  @override
  ConsumerState<AppHost> createState() => _AppHostState();
}

class _AppHostState extends ConsumerState<AppHost> with WidgetsBindingObserver {
  String? _adoptedFor;
  DateTime? _lastResume;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(favoritesProvider, (_, _) {});
    ref.listenManual(contextProvider, (_, next) => _adopt(next.value), fireImmediately: true);
    if (!ref.read(backendProvider).isDemo) {
      unawaited(DiskCachedImage.store().then((s) => s.trim()).then<void>((_) {}).catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final now = DateTime.now();
    final last = _lastResume;
    if (last != null && now.difference(last) < widget.resumeGap) return;
    _lastResume = now;
    unawaited(ref.read(profileRepositoryProvider).onResume().catchError((Object _) {}));
  }

  void _adopt(MyContext? ctx) {
    final a = ctx?.account;
    if (a == null) {
      _adoptedFor = null;
      return;
    }
    if (_adoptedFor == a.profileId) return;
    _adoptedFor = a.profileId;
    final settings = ref.read(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    if (settings.localeCode == null) unawaited(notifier.setLocale(a.locale));
    if (ctx!.dataSaver != settings.dataSaver) unawaited(notifier.setDataSaver(ctx.dataSaver));
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
