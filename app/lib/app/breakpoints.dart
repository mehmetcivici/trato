import 'package:flutter/widgets.dart';

/// Üç düzen (BRIEF "Platform uyumu"): <600 dp alt gezinme, 600–1100 dp
/// gezinme rayı, ≥1100 dp kalıcı yan menü + ana/detay bölmeleri.
/// Pencere genişliğine göre anlık seçilir (masaüstünde pencere daraltılınca da).
enum LayoutSize {
  compact,
  medium,
  expanded;

  static const double mediumMin = 600;
  static const double expandedMin = 1100;

  static LayoutSize forWidth(double w) => w < mediumMin ? compact : (w < expandedMin ? medium : expanded);

  static LayoutSize of(BuildContext context) => forWidth(MediaQuery.sizeOf(context).width);

  bool get isCompact => this == compact;
  bool get isExpanded => this == expanded;
}
