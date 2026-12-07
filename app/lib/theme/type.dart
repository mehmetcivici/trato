import 'package:flutter/material.dart';

/// Tek yazı ailesi: Archivo (değişken; `wght` 100–900, `wdth` 62–125).
///
/// Dosyanın varsayılan ağırlığı 600'dür; bu yüzden her stil `wght` eksenini
/// açıkça verir. Başlıklar geniş (wdth 100–112), veri/etiket satırları dar
/// (wdth 80–88) ve tablo rakamlı.
@immutable
class TratoType extends ThemeExtension<TratoType> {
  const TratoType._();

  static const String family = 'Archivo';

  static const instance = TratoType._();

  /// Ekran başlığı (pazar adı, ürün başlığı masaüstünde).
  TextStyle get display => _s(28, 32, wdth: 112, wght: 700, ls: -0.3);

  /// Bölme ve ürün başlığı.
  TextStyle get title => _s(20, 26, wdth: 108, wght: 660, ls: -0.1);

  /// Bölüm başlığı.
  TextStyle get heading => _s(16, 22, wdth: 104, wght: 640);

  /// Kart başlığı, satır başlığı.
  TextStyle get subheading => _s(14, 19, wdth: 100, wght: 600);

  TextStyle get body => _s(14, 20, wdth: 100, wght: 400);
  TextStyle get bodyStrong => _s(14, 20, wdth: 100, wght: 560);

  /// Veri satırı: dar, tablo rakamlı.
  TextStyle get data => _s(13, 18, wdth: 84, wght: 440, tabular: true);
  TextStyle get dataStrong => _s(13, 18, wdth: 84, wght: 620, tabular: true);

  /// Etiket: dar, küçük harf/normal harf (büyük harf aralıklı etiket yok).
  TextStyle get label => _s(12, 16, wdth: 86, wght: 520, tabular: true);
  TextStyle get small => _s(11, 14, wdth: 84, wght: 460, tabular: true);

  /// Fiyat.
  TextStyle get price => _s(17, 21, wdth: 88, wght: 700, tabular: true);
  TextStyle get priceLarge => _s(26, 30, wdth: 92, wght: 720, tabular: true);

  /// Düğme metni.
  TextStyle get button => _s(14, 18, wdth: 96, wght: 600);

  static TextStyle _s(
    double size,
    double lineHeight, {
    required double wdth,
    required double wght,
    bool tabular = false,
    double ls = 0,
  }) {
    final weightIndex = ((wght / 100).round() - 1).clamp(0, 8);
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      height: lineHeight / size,
      letterSpacing: ls,
      fontWeight: FontWeight.values[weightIndex],
      fontVariations: [FontVariation('wght', wght), FontVariation('wdth', wdth)],
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
      leadingDistribution: TextLeadingDistribution.even,
    );
  }

  @override
  TratoType copyWith() => this;

  @override
  TratoType lerp(TratoType? other, double t) => this;
}
