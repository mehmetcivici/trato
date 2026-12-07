import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../theme/theme.dart';
import '../net_image.dart';
import '../pressable.dart';
import 'price_tag.dart';
import 'supplier_badge.dart';

/// Ürün görseli: [url] verilmişse ağdan (disk önbellekli), yoksa ya da
/// yüklenemezse düz `ground` zemin + ürün adı (BRIEF §3 "Görsel").
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.title,
    this.url,
    this.aspect = 4 / 3,
    this.large = false,
    this.bordered = false,
    this.reserveTopRight = 0,
  });
  final String title;

  /// Sağ üst köşede üstüne binen bir düğme varsa (ör. favori) yer tutucu
  /// yazının sağında bırakılacak boşluk.
  final double reserveTopRight;

  /// Storage açık adresi; listelerde `-thumb`, ürün sayfasında tam boy
  /// (veri tasarrufunda yine `-thumb`).
  final String? url;
  final double aspect;
  final bool large;

  /// `ground` zeminli sayfada sınır görünsün diye 1 px çizgi.
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final placeholder = Container(
      padding: EdgeInsets.all(large ? 20 : 10).copyWith(right: (large ? 20 : 10) + reserveTopRight),
      alignment: Alignment.bottomLeft,
      child: Text(
        title,
        maxLines: large ? 3 : 2,
        overflow: TextOverflow.ellipsis,
        style: (large ? context.t.title : context.t.label).copyWith(color: c.ink3),
      ),
    );
    return AspectRatio(
      aspectRatio: aspect,
      child: Container(
        decoration: BoxDecoration(
          color: c.ground,
          border: bordered ? Border.all(color: c.line) : null,
          borderRadius: bordered ? Shape.r4 : null,
        ),
        clipBehavior: bordered ? Clip.antiAlias : Clip.none,
        child: url == null
            ? placeholder
            : Image(
                image: DiskCachedImage(url!),
                fit: BoxFit.cover,
                semanticLabel: title,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => placeholder,
                frameBuilder: (context, child, frame, sync) => sync || frame != null ? child : const SizedBox.expand(),
              ),
      ),
    );
  }
}

/// Ürün kartı: görsel, başlık, tedarikçi, FOB + indirilmiş maliyet etiketi,
/// MOQ ve termin. Fiyat, liman ve gün ilk bakışta okunur.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.item,
    required this.portName,
    required this.onTap,
    this.imageUrl,
    this.showImage = true,
    this.cornerAction,
  });

  final ProductListItem item;
  final String portName;
  final VoidCallback onTap;

  /// Küçük görselin (`-thumb`) açık adresi.
  final String? imageUrl;
  final bool showImage;

  /// İsteğe bağlı sağ üst köşe eylemi (ör. favori işareti); kartın kendi
  /// dokunuşundan ayrı, kendi dokunma hedefini taşır.
  final Widget? cornerAction;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final title = item.title.resolve(context.lang);

    return Pressable(
      onTap: onTap,
      semanticLabel: title,
      builder: (context, s) => FocusRing(
        visible: s.focused,
        child: Container(
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: Shape.r4,
            border: Border.all(color: s.hovered ? c.lineStrong : c.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, box) {
              final narrow = box.maxWidth < 210;
              final column = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showImage)
                    ProductImage(
                      title: title,
                      url: imageUrl,
                      aspect: imageUrl == null ? 2.4 : 4 / 3,
                      // Dar kartta görsel alanı kısa: iki satırlık ad köşe düğmesinin altına girer.
                      reserveTopRight: cornerAction != null && narrow ? 36 : 0,
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(narrow ? 10 : 12, 10, narrow ? 10 : 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 38,
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.subheading.copyWith(
                              color: s.hovered ? c.seaText : c.ink,
                              fontSize: 13.5,
                              height: 19 / 13.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        SupplierInline(name: item.companyName, verified: item.companyVerified, slug: item.companySlug),
                        const SizedBox(height: 10),
                        PriceTag(
                          fob: f.usd(item.priceAtMoqUsd),
                          unit: l.unitOne(item.unit),
                          fobPort: item.fobPort,
                          landed: item.landedUnitUsd == null ? null : f.usd(item.landedUnitUsd!),
                          portName: portName,
                          size: TagSize.sm,
                          stackedTag: narrow,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${l.moqLine(l.qtyUnit(f, item.moq, item.unit))} · ${l.days(item.leadTimeDays)}',
                          style: t.small.copyWith(color: c.ink2, fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              );
              if (cornerAction == null) return column;
              return Stack(
                children: [
                  column,
                  Positioned(top: 0, right: 0, child: cornerAction!),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
