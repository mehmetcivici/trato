import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/brand.dart';
import '../features/account/app_host.dart';
import '../l10n/l10n.dart';
import '../state/providers.dart';
import '../theme/theme.dart';
import 'menu_bar.dart';
import 'router.dart';

class TratoApp extends ConsumerStatefulWidget {
  const TratoApp({
    super.key,
    this.initialLocation = '/',
    this.includeDebugRoutes = kDebugMode,
    this.platformMenus = false,
  });

  /// Testler ve derin bağlantı için başlangıç rotası.
  final String initialLocation;
  final bool includeDebugRoutes;

  /// macOS menü çubuğu (testlerde kapalı: platform kanalı yok).
  final bool platformMenus;

  @override
  ConsumerState<TratoApp> createState() => _TratoAppState();
}

class _TratoAppState extends ConsumerState<TratoApp> {
  /// Oturum değişince yönlendirmeyi yeniden değerlendirir.
  final _sessionTick = ValueNotifier<int>(0);

  late final GoRouter _router = buildRouter(
    initialLocation: widget.initialLocation,
    includeDebugRoutes: widget.includeDebugRoutes,
    session: () => ref.read(contextProvider),
    refresh: _sessionTick,
  );

  @override
  void dispose() {
    _router.dispose();
    _sessionTick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    ref.listen(contextProvider, (prev, next) {
      final a = prev?.value;
      final b = next.value;
      if (a?.email != b?.email || a?.account?.profileId != b?.account?.profileId || prev?.hasValue != next.hasValue) {
        _sessionTick.value++;
      }
    });
    return MaterialApp.router(
      title: Brand.displayName,
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: settings.themeMode,
      locale: settings.localeCode == null ? null : Locale(settings.localeCode!),
      supportedLocales: supportedLocales,
      localeListResolutionCallback: (device, supported) =>
          resolveAppLocale(saved: settings.localeCode, device: device ?? const []),
      localizationsDelegates: const [
        L10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final app = AppHost(child: child ?? const SizedBox.shrink());
        if (!widget.platformMenus) return app;
        return AppMenuBar(router: _router, child: app);
      },
    );
  }
}
