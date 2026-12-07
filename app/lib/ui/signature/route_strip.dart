import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/theme.dart';

/// İmza öge 3 — Rota şeridi: `Mersin TRMER ──── 24 días ───▸ La Guaira VELAG`.
/// 300 dp'den dar alanda yalnız liman kodları kalır.
class RouteStrip extends StatelessWidget {
  const RouteStrip({
    super.key,
    required this.originCode,
    required this.originName,
    required this.destCode,
    required this.destName,
    this.days,
    this.small = false,
  });

  final String originCode;
  final String originName;
  final String destCode;
  final String destName;

  /// Yol süresi; bilinmiyorsa yalnız çizgi.
  final int? days;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final daysText = days == null ? '' : context.l.days(days!);
    final nameStyle = (small ? t.label : t.subheading.copyWith(fontSize: 13.5)).copyWith(color: c.ink);
    final codeStyle = (small ? t.small : t.data).copyWith(color: c.ink3);

    return Semantics(
      label: '$originName ($originCode) → $destName ($destCode), $daysText',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 300;
            final (originCap, destCap) = wide
                ? _nameCaps(context, box.maxWidth, nameStyle, codeStyle, daysText)
                : (0.0, 0.0);
            Widget end(String name, String code, double cap) {
              final parts = <Widget>[
                if (wide)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: cap),
                    child: Text(name, style: nameStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                if (wide) const SizedBox(width: 5),
                Text(code, style: wide ? codeStyle : codeStyle.copyWith(color: c.ink2)),
              ];
              return Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: parts,
              );
            }

            return Row(
              children: [
                end(originName, originCode, originCap),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: Container(height: 1, color: c.ink3)),
                      if (days != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(daysText, style: (small ? t.small : t.data).copyWith(color: c.ink2)),
                        ),
                      Expanded(child: Container(height: 1, color: c.ink3)),
                      CustomPaint(size: const Size(5, 7), painter: _Arrow(c.ink3)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                end(destName, destCode, destCap),
              ],
            );
          },
        ),
      ),
    );
  }
}

extension on RouteStrip {
  /// Liman adlarının en geniş payı. Çizgi + gün yazısı için en az yer kalır;
  /// kalan yer adlara paylaştırılır (kısa ad artanı uzun ada bırakır). Böylece
  /// yer varken "İstanbul (Amba…" gibi gereksiz kesilme olmaz.
  (double, double) _nameCaps(BuildContext context, double width, TextStyle name, TextStyle code, String daysText) {
    final scaler = MediaQuery.textScalerOf(context);
    final dir = Directionality.of(context);
    // Text gibi ölç: ortam yazı biçimiyle (aile, eksenler) birleştir.
    final base = DefaultTextStyle.of(context).style;
    double w(String s, TextStyle st) {
      final p = TextPainter(
        text: TextSpan(text: s, style: base.merge(st)),
        textDirection: dir,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final out = p.width.ceilToDouble();
      p.dispose();
      return out;
    }

    final t = context.t;
    final dayStyle = small ? t.small : t.data;
    // 2 × (ad–kod arası 5 + kod) + iki yan 8 + çizgi (iki parça en az 8 + ok 5) + gün yazısı (+12 iç boşluk).
    final fixed =
        w(originCode, code) + w(destCode, code) + 10 + 16 + 21 + (days == null ? 0 : w(daysText, dayStyle) + 12);
    final room = (width - fixed).clamp(0.0, double.infinity);
    final o = w(originName, name);
    final d = w(destName, name);
    if (o + d <= room) return (o, d);
    final half = room / 2;
    if (o <= half) return (o, room - o);
    if (d <= half) return (room - d, d);
    return (half, half);
  }
}

class _Arrow extends CustomPainter {
  _Arrow(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, size.height / 2)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Arrow old) => old.color != color;
}
