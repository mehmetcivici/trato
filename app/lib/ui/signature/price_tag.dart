import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/theme.dart';
import 'tag_shape.dart';

enum TagSize { sm, md, lg }

/// İmza öge 1 — indirilmiş maliyet etiketi:
/// sarı `tag` zemin, sol kenarı çentikli: "≈ $4,82 puesto en La Guaira".
///
/// [stacked] dar kartlarda tutarı üstte, "puesto en …" yazısını altta verir.
class LandedTag extends StatelessWidget {
  const LandedTag({
    super.key,
    required this.amount,
    required this.portName,
    this.size = TagSize.md,
    this.stacked = false,
  });

  /// Biçimlenmiş tutar (`$6,21`).
  final String amount;
  final String portName;
  final TagSize size;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final label = context.l.landedTag(portName);
    final (double fs, EdgeInsets pad, double notch) = switch (size) {
      TagSize.sm => (12.0, const EdgeInsets.fromLTRB(12, 3, 7, 3), 5.0),
      TagSize.md => (13.5, const EdgeInsets.fromLTRB(14, 4, 9, 4), 6.0),
      TagSize.lg => (17.0, const EdgeInsets.fromLTRB(18, 6, 12, 6), 8.0),
    };
    final amountStyle = t.dataStrong.copyWith(
      fontSize: stacked ? fs + 2 : fs,
      color: c.onTag,
      fontVariations: const [FontVariation('wght', 720), FontVariation('wdth', 88)],
    );
    final labelStyle = t.data.copyWith(fontSize: stacked ? fs - 1.5 : fs, color: c.onTag, height: 1.2);

    final Widget content = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('≈ $amount', style: amountStyle, maxLines: 1),
              Text(label, style: labelStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          )
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '≈ $amount ', style: amountStyle),
                TextSpan(text: label, style: labelStyle),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );

    return Semantics(
      label: '≈ $amount $label, ${context.l.estimated}',
      child: ExcludeSemantics(
        child: ClipPath(
          clipper: NotchClipper(notch: notch),
          child: Container(color: c.tag, padding: pad, child: content),
        ),
      ),
    );
  }
}

/// FOB fiyatı (sade yazı) + altında indirilmiş maliyet etiketi.
class PriceTag extends StatelessWidget {
  const PriceTag({
    super.key,
    required this.fob,
    required this.unit,
    required this.fobPort,
    this.landed,
    this.portName = '',
    this.size = TagSize.md,
    this.stackedTag = false,
  });

  /// Biçimlenmiş FOB birim fiyatı.
  final String fob;

  /// Kısa birim (`ud`, `caja`, `m²`).
  final String unit;
  final String fobPort;
  final String? landed;
  final String portName;
  final TagSize size;
  final bool stackedTag;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final priceStyle = switch (size) {
      TagSize.sm => t.price.copyWith(fontSize: 16),
      TagSize.md => t.price,
      TagSize.lg => t.priceLarge,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: fob,
                style: priceStyle.copyWith(color: c.ink),
              ),
              TextSpan(
                text: ' /$unit · ${context.l.fobAt(fobPort)}',
                style: (size == TagSize.lg ? t.data : t.small).copyWith(color: c.ink2),
              ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (landed != null) ...[
          SizedBox(height: size == TagSize.lg ? 8 : 5),
          LandedTag(amount: landed!, portName: portName, size: size, stacked: stackedTag),
        ],
      ],
    );
  }
}
