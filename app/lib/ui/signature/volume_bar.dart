import 'package:flutter/material.dart';

import '../../theme/theme.dart';

/// İmza öge 2 — Hacim çubuğu.
///
/// Bir 40HC'nin yandan görünüş oranında (≈ 5:1) dikdörtgen: girilen hacmin bir
/// konteynerde ne kadar yer tuttuğunu gösterir (teklif formu, "40HC'de %x").
/// Dolu kısım `tag` (kesikli çerçeve), boş kısım oluklu sac (ince dikey
/// çizgiler); uçlarda köşe dikmeleri. Yalnız hacim gösterimidir, rezervasyon yok.
class VolumeBar extends StatelessWidget {
  const VolumeBar({super.key, required this.capacity, required this.volume, this.semanticLabel, this.aspect = 5});

  /// Konteynerin kullanılabilir hacmi (m³).
  final double capacity;

  /// Gösterilen hacim (m³); kapasiteyi aşan kısım çizilmez.
  final double volume;
  final String? semanticLabel;
  final double aspect;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      image: true,
      child: AspectRatio(
        aspectRatio: aspect,
        child: CustomPaint(
          painter: _VolumePainter(capacity: capacity, volume: volume, c: context.c),
        ),
      ),
    );
  }
}

class _VolumePainter extends CustomPainter {
  _VolumePainter({required this.capacity, required this.volume, required this.c});

  final double capacity;
  final double volume;
  final TratoColors c;

  @override
  void paint(Canvas canvas, Size size) {
    const post = 3.0;
    final outer = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(Shape.radiusTag));
    canvas.save();
    canvas.clipRRect(outer);

    // Oluklu sac zemin.
    canvas.drawRect(Offset.zero & size, Paint()..color = c.paper);
    final rib = Paint()
      ..color = c.line
      ..strokeWidth = 1;
    for (double x = post + 0.5; x < size.width - post; x += 4) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), rib);
    }

    final inner = size.width - post * 2;
    final width = capacity <= 0 ? 0.0 : (volume / capacity).clamp(0, 1) * inner;
    if (width > 0) {
      final r = Rect.fromLTWH(post, 0, width, size.height);
      canvas.drawRect(r, Paint()..color = c.tag.withValues(alpha: 0.45));
      canvas.drawRect(
        r.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = c.tagDeep,
      );
    }

    // Köşe dikmeleri.
    final posts = Paint()..color = c.ink2;
    canvas.drawRect(Rect.fromLTWH(0, 0, post, size.height), posts);
    canvas.drawRect(Rect.fromLTWH(size.width - post, 0, post, size.height), posts);
    canvas.restore();

    canvas.drawRRect(
      outer.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = c.ink2,
    );
  }

  @override
  bool shouldRepaint(_VolumePainter old) => old.capacity != capacity || old.volume != volume || old.c != c;
}
