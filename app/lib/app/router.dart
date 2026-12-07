import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models.dart';
import '../features/account/account_screen.dart';
import '../features/auth/auth_screens.dart';
import '../features/favorites/favorites_screen.dart';
import '../features/gallery/gallery_screen.dart';
import '../features/market/market_screen.dart';
import '../features/messages/messages_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/orders/orders_screen.dart';
import '../features/product/product_screen.dart';
import '../features/quotes/quote_form_screen.dart';
import '../features/rfqs/rfqs_screen.dart';
import '../features/supplier/company_profile_screen.dart';
import '../features/supplier/my_products_screen.dart';
import '../features/supplier/storefront_screen.dart';
import '../l10n/l10n.dart';
import '../theme/theme.dart';
import '../ui/button.dart';
import '../ui/states.dart';
import 'breakpoints.dart';
import 'shell.dart';

/// Rotalar (derin bağlantıya uygun; web ile aynı İspanyolca yollar):
///
/// ```
/// /                       Mercado
/// /producto/:slug         Ürün (web: /[lang]/producto/[slug])
/// /solicitudes[/:id]      Talepler (geniş ekranda liste + detay)
/// /mensajes[/:id]         Mesajlar (darda liste → sohbet, geniş ekranda 2–3 bölme)
/// /pedidos[/:id]          Siparişler
/// /cuenta[/favoritos]     Hesap (favoriler alt rota)
/// /notificaciones         Bildirimler (telefonda tam ekran; geniş ekranda panel)
/// /mis-productos          Tedarikçi: Ürünlerim (liste/tablo + koşul düzenleme)
/// /proveedores/:slug      Halka açık tedarikçi vitrini (oturumsuz)
/// /cuenta/empresa         Şirket profili (tedarikçi + alıcı; salt okunur + doğrulama isteği)
/// /entrar?de=  /registro  /registro/empresa   Kimlik ve kayıt tamamlama
/// /dev/galeria            Bileşen galerisi (yalnız hata ayıklama derlemesi)
/// ```
GoRouter buildRouter({
  String initialLocation = '/',
  bool includeDebugRoutes = kDebugMode,
  AsyncValue<MyContext> Function()? session,
  Listenable? refresh,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: refresh,
    redirect: session == null ? null : (context, state) => authRedirect(session(), state.uri),
    routes: [
      GoRoute(
        path: '/entrar',
        builder: (context, state) => SignInScreen(from: state.uri.queryParameters['de']),
      ),
      GoRoute(
        path: '/registro',
        builder: (context, state) => SignUpScreen(from: state.uri.queryParameters['de']),
        routes: [GoRoute(path: 'empresa', builder: (context, state) => const OnboardingScreen())],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AdaptiveShell(shell: shell, state: state),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                pageBuilder: (context, state) => const NoTransitionPage(child: MarketScreen()),
                routes: [
                  GoRoute(
                    path: 'producto/:slug',
                    pageBuilder: (context, state) =>
                        _stackPage(context, state, ProductScreen(slug: state.pathParameters['slug']!)),
                  ),
                  GoRoute(
                    path: 'proveedores/:slug',
                    pageBuilder: (context, state) =>
                        _stackPage(context, state, StorefrontScreen(slug: state.pathParameters['slug']!)),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              ShellRoute(
                builder: (context, state, child) => RfqsLayout(selectedId: state.pathParameters['id'], child: child),
                routes: [
                  GoRoute(
                    path: '/solicitudes',
                    pageBuilder: (context, state) => const NoTransitionPage(child: RfqsIndex()),
                    routes: [
                      GoRoute(
                        path: ':id',
                        pageBuilder: (context, state) =>
                            _detailPage(context, state, RfqDetailPage(id: state.pathParameters['id']!)),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              ShellRoute(
                builder: (context, state, child) => MessagesLayout(
                  selectedId: state.pathParameters['id'],
                  composing: state.uri.path.endsWith('/cotizar'),
                  child: child,
                ),
                routes: [
                  GoRoute(
                    path: '/mensajes',
                    pageBuilder: (context, state) => const NoTransitionPage(child: MessagesIndex()),
                    routes: [
                      GoRoute(
                        path: ':id',
                        pageBuilder: (context, state) => _detailPage(
                          context,
                          state,
                          ChatPage(
                            conversationId: state.pathParameters['id']!,
                            sampleProductId: state.uri.queryParameters['muestra'] == '1'
                                ? state.uri.queryParameters['producto']
                                : null,
                          ),
                        ),
                        routes: [
                          // Tedarikçinin teklif formu (app-orders).
                          GoRoute(
                            path: 'cotizar',
                            pageBuilder: (context, state) => _detailPage(
                              context,
                              state,
                              QuoteComposePage(
                                conversationId: state.pathParameters['id']!,
                                rfqId: state.uri.queryParameters['rfq'],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              ShellRoute(
                builder: (context, state, child) => OrdersLayout(selectedId: state.pathParameters['id'], child: child),
                routes: [
                  GoRoute(
                    path: '/pedidos',
                    pageBuilder: (context, state) => const NoTransitionPage(child: OrdersIndex()),
                    routes: [
                      GoRoute(
                        path: ':id',
                        pageBuilder: (context, state) =>
                            _detailPage(context, state, OrderDetailPage(id: state.pathParameters['id']!)),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cuenta',
                pageBuilder: (context, state) => const NoTransitionPage(child: AccountScreen()),
                routes: [
                  GoRoute(
                    path: 'favoritos',
                    pageBuilder: (context, state) => _stackPage(context, state, const FavoritesScreen()),
                  ),
                  GoRoute(
                    path: 'empresa',
                    pageBuilder: (context, state) => _stackPage(context, state, const CompanyProfileScreen()),
                  ),
                ],
              ),
            ],
          ),
          // Tedarikçi: kendi kataloğu (düzenleme aynı ekranda bölme/alt sayfa; yeni ürün web panelinde).
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/mis-productos',
                pageBuilder: (context, state) => const NoTransitionPage(child: MyProductsScreen()),
              ),
            ],
          ),
        ],
      ),
      GoRoute(path: '/notificaciones', builder: (context, state) => const NotificationsScreen()),
      if (includeDebugRoutes) GoRoute(path: '/dev/galeria', builder: (context, state) => const GalleryScreen()),
    ],
    errorBuilder: (context, state) => const _NotFound(),
  );
}

/// Oturum gerektiren yollar (oturumsuz kullanıcı pazar, ürün, vitrin ve talep
/// panolarını gezebilir).
const protectedPrefixes = ['/mensajes', '/pedidos', '/cuenta', '/mis-productos', '/notificaciones'];

/// Kimlik yönlendirmesi (saf işlev; testlenir):
/// * oturum yok + korumalı yol → `/entrar?de=<yol>`
/// * oturum var + profil yok → `/registro/empresa`
/// * oturum + profil var + kimlik ekranı → `de` ya da role göre ana sayfa
/// * `my_context` henüz gelmediyse karar verilmez.
String? authRedirect(AsyncValue<MyContext> session, Uri uri) {
  final ctx = session.value;
  if (ctx == null) return null;
  final path = uri.path;
  final isAuthPage = path == '/entrar' || path == '/registro';
  final isOnboarding = path == '/registro/empresa';
  final protected = protectedPrefixes.any((p) => path == p || path.startsWith('$p/'));
  if (!ctx.signedIn) {
    if (protected || isOnboarding) return '/entrar?de=${Uri.encodeComponent(uri.toString())}';
    return null;
  }
  if (ctx.needsOnboarding) return isOnboarding ? null : '/registro/empresa';
  final supplier = ctx.role == AccountRole.supplier;
  bool supplierOnly(String p) => supplierPrefixes.any((x) => p == x || p.startsWith('$x/'));
  if (isAuthPage || isOnboarding) {
    final from = uri.queryParameters['de'];
    if (from != null &&
        from.startsWith('/') &&
        !from.startsWith('/entrar') &&
        !from.startsWith('/registro') &&
        (supplier || !supplierOnly(Uri.parse(from).path))) {
      return from;
    }
    return supplier ? '/mis-productos' : '/';
  }
  // Tedarikçi ekranları alıcıya kapalı (veri sunucuda zaten korunur; inceleme D10).
  if (!supplier && supplierOnly(path)) return '/';
  return null;
}

/// Yalnız tedarikçi rolüne açık yollar.
const supplierPrefixes = ['/mis-productos'];

/// Yığına binen sayfa (ürün): platformun geçişiyle.
Page<void> _stackPage(BuildContext context, GoRouterState state, Widget child) =>
    MaterialPage<void>(key: state.pageKey, child: child);

/// Ana/detay: darda yığına biner (platform geçişi + geri hareketi); geniş ekranda
/// liste kabukta sabit kaldığı için detay bölmesi geçişsiz değişir.
///
/// Sayfa tipi boyuttan bağımsız TEK tiptir: 600 dp eşiği geçilince (döndürme,
/// pencere boyutu) Navigator rotayı yeniden kurmaz, detaydaki girdi korunur.
/// Geçiş biçimi ve süresi kurulumda değil, her karede boyuta göre seçilir.
Page<void> _detailPage(BuildContext context, GoRouterState state, Widget child) {
  final compact = LayoutSize.of(context).isCompact;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: compact ? const Duration(milliseconds: 300) : Duration.zero,
    reverseTransitionDuration: compact ? const Duration(milliseconds: 300) : Duration.zero,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final route = ModalRoute.of(context);
      if (!LayoutSize.of(context).isCompact || route is! PageRoute<void>) return child;
      return Theme.of(context).pageTransitionsTheme
          .buildTransitions<void>(route, context, animation, secondaryAnimation, child);
    },
  );
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.ground,
    body: EmptyState(
      title: context.l.notFound,
      action: TButton(label: context.l.goHome, onPressed: () => context.go('/')),
    ),
  );
}
