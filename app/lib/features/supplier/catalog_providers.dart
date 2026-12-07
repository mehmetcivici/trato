import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/share.dart';
import '../../domain/catalog_admin.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/icons.dart';

/// Ürünlerim (oturum değişince yeniden kurulur).
final myProductsProvider = StreamProvider.autoDispose<List<MyProduct>>((ref) {
  ref.watch(contextProvider.select((c) => c.value?.account?.companyId));
  return ref.watch(catalogAdminRepositoryProvider).watchMyProducts();
});

final myCompanyProvider = FutureProvider.autoDispose<CompanyProfile>((ref) {
  ref.watch(contextProvider.select((c) => c.value?.account?.companyId));
  return ref.watch(catalogAdminRepositoryProvider).myCompany();
});

final supplierBySlugProvider = FutureProvider.autoDispose.family<SupplierProfile?, String>(
  (ref, slug) => ref.watch(catalogAdminRepositoryProvider).supplierBySlug(slug),
);

final supplierReviewsProvider = FutureProvider.autoDispose.family<List<SupplierReview>, String>(
  (ref, id) => ref.watch(catalogAdminRepositoryProvider).supplierReviews(id),
);

/// Durum etiketi tonu.
Tone statusTone(ProductStatus s) => switch (s) {
  ProductStatus.active => Tone.ok,
  ProductStatus.paused => Tone.tag,
  ProductStatus.draft => Tone.neutral,
};

String statusLabel(L10n l, ProductStatus s) => switch (s) {
  ProductStatus.active => l.supplierStatusActive,
  ProductStatus.paused => l.supplierStatusPaused,
  ProductStatus.draft => l.supplierStatusDraft,
};

/// Yeni ürün, fotoğraf, metin ve şirket profili düzenleme web panelinde:
/// sade bir satır + web adresine bağlantı.
class WebPanelNote extends StatelessWidget {
  const WebPanelNote({super.key, required this.text, required this.path});
  final String text;

  /// Web yolu (dil öneki hariç), ör. `/proveedor/productos`.
  final String path;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Icon(AppIcons.note, size: 16, color: c.ink3),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: context.t.data.copyWith(color: c.ink2)),
        ),
        const SizedBox(width: 8),
        TLink(
          label: context.l.supplierOpenWebPanel,
          onTap: () => launchUrl(Uri.parse(webUrl(context.lang, path)), mode: LaunchMode.externalApplication),
        ),
      ],
    );
  }
}

/// Dikdörtgen düğmeyle durum menüsü (hızlı değiştirme).
Future<ProductStatus?> showStatusMenu(BuildContext context, Offset at, ProductStatus current) {
  final c = context.c;
  final l = context.l;
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  return showMenu<ProductStatus>(
    context: context,
    position: RelativeRect.fromRect(at & const Size(1, 1), Offset.zero & overlay.size),
    items: [
      for (final s in ProductStatus.values)
        PopupMenuItem(
          value: s,
          height: context.controlHeight,
          child: Row(
            children: [
              SizedBox(width: 22, child: s == current ? Icon(AppIcons.check, size: 16, color: c.seaText) : null),
              StatusLabel(statusLabel(l, s), tone: statusTone(s)),
            ],
          ),
        ),
    ],
  );
}
