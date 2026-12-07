import 'package:flutter/material.dart';

/// BRIEF §3 renk belirteçleri. Arayüzde renk yalnız buradan okunur.
@immutable
class TratoColors extends ThemeExtension<TratoColors> {
  const TratoColors({
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.paper,
    required this.ground,
    required this.line,
    required this.lineStrong,
    required this.sea,
    required this.seaDeep,
    required this.seaWash,
    required this.seaText,
    required this.onSea,
    required this.tag,
    required this.tagDeep,
    required this.onTag,
    required this.signal,
    required this.signalWash,
    required this.ok,
    required this.hover,
  });

  final Color ink;
  final Color ink2;
  final Color ink3;
  final Color paper;
  final Color ground;
  final Color line;

  /// Odak ve seçili kenarlar için `line`'dan bir ton koyu çizgi.
  final Color lineStrong;
  final Color sea;
  final Color seaDeep;
  final Color seaWash;

  /// `paper` üzerinde okunacak `sea` (koyu temada açılır).
  final Color seaText;
  final Color onSea;

  /// Yalnız fiyat etiketi ve "puesto en Venezuela" vurgusu.
  final Color tag;
  final Color tagDeep;
  final Color onTag;
  final Color signal;
  final Color signalWash;
  final Color ok;

  /// Fareyle üzerine gelme zemini.
  final Color hover;

  static const light = TratoColors(
    ink: Color(0xFF13211C),
    ink2: Color(0xFF4A5852),
    ink3: Color(0xFF7C8782),
    paper: Color(0xFFFFFFFF),
    ground: Color(0xFFF2F4F1),
    line: Color(0xFFD9DDD7),
    lineStrong: Color(0xFFB4BBB5),
    sea: Color(0xFF0F5C4D),
    seaDeep: Color(0xFF0A4238),
    seaWash: Color(0xFFE3EFEA),
    seaText: Color(0xFF0F5C4D),
    onSea: Color(0xFFFFFFFF),
    tag: Color(0xFFFFD23F),
    tagDeep: Color(0xFF7A5B00),
    onTag: Color(0xFF13211C),
    signal: Color(0xFFD9432F),
    signalWash: Color(0xFFFBE9E6),
    ok: Color(0xFF1F8A4C),
    hover: Color(0xFFF6F8F5),
  );

  /// Koyu tema: aynı ilişkiler, koyu zemin. `tag` sabit kalır (etiket her
  /// iki temada aynı nesnedir); `sea` dolu düğmede okunur kalacak kadar açılır.
  static const dark = TratoColors(
    ink: Color(0xFFE6ECE8),
    ink2: Color(0xFFAAB5AF),
    ink3: Color(0xFF7D8983),
    paper: Color(0xFF161E1A),
    ground: Color(0xFF0E1411),
    line: Color(0xFF2B3631),
    lineStrong: Color(0xFF45524B),
    sea: Color(0xFF1E7A65),
    seaDeep: Color(0xFF17604F),
    seaWash: Color(0xFF173A31),
    seaText: Color(0xFF6CC7AE),
    onSea: Color(0xFFFFFFFF),
    tag: Color(0xFFFFD23F),
    tagDeep: Color(0xFFE0B52C),
    onTag: Color(0xFF13211C),
    signal: Color(0xFFF0644F),
    signalWash: Color(0xFF3A1F1A),
    ok: Color(0xFF45B874),
    hover: Color(0xFF1C2621),
  );

  @override
  TratoColors copyWith() => this;

  @override
  TratoColors lerp(TratoColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return TratoColors(
      ink: l(ink, other.ink),
      ink2: l(ink2, other.ink2),
      ink3: l(ink3, other.ink3),
      paper: l(paper, other.paper),
      ground: l(ground, other.ground),
      line: l(line, other.line),
      lineStrong: l(lineStrong, other.lineStrong),
      sea: l(sea, other.sea),
      seaDeep: l(seaDeep, other.seaDeep),
      seaWash: l(seaWash, other.seaWash),
      seaText: l(seaText, other.seaText),
      onSea: l(onSea, other.onSea),
      tag: l(tag, other.tag),
      tagDeep: l(tagDeep, other.tagDeep),
      onTag: l(onTag, other.onTag),
      signal: l(signal, other.signal),
      signalWash: l(signalWash, other.signalWash),
      ok: l(ok, other.ok),
      hover: l(hover, other.hover),
    );
  }
}

/// Biçim belirteçleri: köşe, çizgi, aralık.
abstract final class Shape {
  static const double radius = 4; // kart, girdi, düğme
  static const double radiusTag = 2; // etiket, çip
  static const double hairline = 1;

  static const BorderRadius r4 = BorderRadius.all(Radius.circular(radius));
  static const BorderRadius r2 = BorderRadius.all(Radius.circular(radiusTag));
}

/// 4'ün katları. Boşluk bilgiyi ayırmak içindir.
abstract final class Gap {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
}
