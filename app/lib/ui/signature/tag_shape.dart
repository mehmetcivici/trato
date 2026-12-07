import 'package:flutter/material.dart';

import '../../config/brand.dart';
import '../../theme/theme.dart';

/// İmza öge 1'in biçimi: sol kenarı V çentikli dikdörtgen.
/// Web'deki `clip-path: polygon(0 0, 100% 0, 100% 100%, 0 100%, 6px 50%)` ile aynı.
Path notchedTagPath(Size size, {double notch = 6, double radius = Shape.radiusTag}) {
  final w = size.width;
  final h = size.height;
  final r = radius.clamp(0, h / 4).toDouble();
  return Path()
    ..moveTo(0, 0)
    ..lineTo(w - r, 0)
    ..quadraticBezierTo(w, 0, w, r)
    ..lineTo(w, h - r)
    ..quadraticBezierTo(w, h, w - r, h)
    ..lineTo(0, h)
    ..lineTo(notch, h / 2)
    ..close();
}

class NotchClipper extends CustomClipper<Path> {
  const NotchClipper({this.notch = 6});
  final double notch;

  @override
  Path getClip(Size size) => notchedTagPath(size, notch: notch);

  @override
  bool shouldReclip(NotchClipper old) => old.notch != notch;
}

/// Logo: çentikli etiket + küçük harf kelime işareti (Archivo wdth 112 / 700).
/// Geçici logo; ad `Brand.wordmark`'tan gelir.
class Logo extends StatelessWidget {
  const Logo({super.key, this.height = 22, this.showWordmark = true});
  final double height;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final mark = ClipPath(
      clipper: NotchClipper(notch: height * 0.26),
      child: Container(width: height * 0.82, height: height * 0.82, color: c.tag),
    );
    if (!showWordmark) return Semantics(label: Brand.displayName, child: mark);
    return Semantics(
      label: Brand.displayName,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            mark,
            SizedBox(width: height * 0.28),
            Text(
              Brand.wordmark,
              style: TextStyle(
                fontFamily: TratoType.family,
                fontSize: height,
                height: 1,
                letterSpacing: -0.02 * height,
                color: c.ink,
                fontWeight: FontWeight.w700,
                fontVariations: const [FontVariation('wght', 700), FontVariation('wdth', 112)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
