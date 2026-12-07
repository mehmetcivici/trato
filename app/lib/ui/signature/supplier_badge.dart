import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../theme/theme.dart';
import '../basics.dart';
import '../icons.dart';
import '../pressable.dart';

/// Tedarikçi adı → halka açık vitrin (`/proveedores/:slug`); yönlendirici yoksa düz metin.
class _StorefrontLink extends StatelessWidget {
  const _StorefrontLink({required this.slug, required this.builder});
  final String? slug;
  final Widget Function(bool hovered) builder;

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (slug == null || slug!.isEmpty || router == null) return builder(false);
    return Pressable(
      onTap: () => router.push('/proveedores/$slug'),
      button: false,
      builder: (context, s) => FocusRing(visible: s.focused, child: builder(s.hovered)),
    );
  }
}

/// Doğrulama işareti: yalnız `verified` için `sea`; bekleyen için nötr metin.
class VerificationMark extends StatelessWidget {
  const VerificationMark(this.status, {super.key, this.showLabel = true});
  final Verification status;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final (label, color, icon) = switch (status) {
      Verification.verified => (l.verified, c.seaText, AppIcons.verified),
      Verification.pending => (l.verificationPending, c.ink3, AppIcons.clock),
      _ => (l.unverified, c.ink3, null),
    };
    return Tooltip(
      message: label,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) Icon(icon, size: 14, color: color),
          if (showLabel) ...[
            if (icon != null) const SizedBox(width: 3),
            Text(label, style: context.t.small.copyWith(color: color, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

/// Satır içi tedarikçi: ad + doğrulama simgesi (ürün kartında).
class SupplierInline extends StatelessWidget {
  const SupplierInline({super.key, required this.name, required this.verified, this.slug});
  final String name;
  final bool verified;

  /// Verilirse ad vitrine bağlantıdır.
  final String? slug;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Flexible(
          child: _StorefrontLink(
            slug: slug,
            builder: (hovered) => Text(
              name,
              style: context.t.label.copyWith(
                color: hovered ? c.seaText : c.ink2,
                decoration: hovered ? TextDecoration.underline : null,
                decorationColor: c.seaText,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (verified) ...[
          const SizedBox(width: 4),
          Tooltip(
            message: context.l.verified,
            child: Icon(AppIcons.verified, size: 13, color: c.seaText),
          ),
        ],
      ],
    );
  }
}

/// Tedarikçi kutusu: güven sinyalleri rakamla (yanıt süresi, ihracat yılı,
/// teslim edilmiş sipariş değerlendirmesi, sertifikalar).
class SupplierBadge extends StatelessWidget {
  const SupplierBadge({super.key, required this.supplier, this.trailing, this.dense = false, this.link = true});
  final SupplierSummary supplier;
  final Widget? trailing;
  final bool dense;

  /// Ad vitrine bağlantı mı (vitrinin kendisinde false).
  final bool link;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final s = supplier;
    final place = [s.city, s.region].whereType<String>().where((e) => e.isNotEmpty).toSet().join(', ');

    final facts = <String>[
      if (s.avgResponseMinutes != null) l.respondsIn(l.duration(f, s.avgResponseMinutes!)),
      if (s.exportSince != null) l.exportsSince('${s.exportSince}'),
      if (!dense && s.employeesRange != null) l.employees(s.employeesRange!),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Monogram(s.name, size: dense ? 32 : 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StorefrontLink(
                    slug: link ? s.slug : null,
                    builder: (hovered) => Text(
                      s.name,
                      style: t.subheading.copyWith(
                        color: hovered ? c.seaText : c.ink,
                        decoration: hovered ? TextDecoration.underline : null,
                        decorationColor: c.seaText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      VerificationMark(s.verification),
                      if (place.isNotEmpty) Text(place, style: t.small.copyWith(color: c.ink2, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(facts.join(' · '), style: t.data.copyWith(color: c.ink2)),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            if (s.ratingAvg != null) ...[Icon(AppIcons.star, size: 14, color: c.tagDeep), const SizedBox(width: 3)],
            Flexible(
              child: Text(
                s.ratingAvg != null ? l.ratingLine(f.number(s.ratingAvg!, decimals: 1), s.ratingCount) : l.noRatings,
                style: t.data.copyWith(color: c.ink2),
              ),
            ),
          ],
        ),
        if (!dense && s.certifications.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final cert in s.certifications)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    border: Border.all(color: c.line),
                    borderRadius: Shape.r2,
                  ),
                  child: Text(cert, style: t.small.copyWith(color: c.ink2)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
