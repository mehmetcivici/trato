/// Kullanıcının yazdığı sayıları okuma — uygulamadaki TÜM sayı girişleri
/// (miktar, fiyat, m³, navlun, tutar, gün) bu dosyadan geçer.
///
/// Kural (dile göre ondalık işareti D, binlik işareti G; es/tr ve diğer diller
/// D=`,` G=`.`, en D=`.` G=`,`):
/// * Boşluklar (NBSP dahil) ve baştaki `$` yok sayılır; boş girdi → `null`.
/// * İzinli: rakam, D, G, baştaki tek `-`. Başka her şey (`abc`, `1e3`, `+5`) geçersiz.
/// * D en çok bir kez geçer ve her zaman ondalıktır (`4,0` es → 4; `0.4` en → 0.4).
/// * G yalnız D'den önce ve geçerli üçlü gruplamayla gelir (`1.000`, `12.345.678`;
///   ilk grup 1–3 hane, sıfırla başlamaz). Aksi her yazım — es'te `1.5`, `0.580`,
///   en'de `0,4`, ya da D'den sonra G (`1,000.5` es) — BELİRSİZDİR: sessizce bir
///   sayıya çevrilmez, geçersiz sayılır ve form doğrulama hatası gösterir.
/// * Geçersiz → [parseDecimal] `NaN` döndürür ([tryParseDecimal] `null`).
library;

/// Girdi sorunu: boş ya da okunamaz/belirsiz.
enum DecimalIssue { empty, invalid }

const _strip = r'[\s   ]';

/// Ondalık ve binlik işaretleri: (D, G).
(String, String) decimalMarks(String lang) => lang == 'en' ? ('.', ',') : (',', '.');

/// Boş → null, geçersiz/belirsiz → NaN, aksi sayı.
double? parseDecimal(String? raw, String lang) {
  var s = (raw ?? '').replaceAll(RegExp(_strip), '');
  if (s.startsWith(r'$')) s = s.substring(1);
  if (s.isEmpty) return null;
  final (d, g) = decimalMarks(lang);
  var neg = false;
  if (s.startsWith('-')) {
    neg = true;
    s = s.substring(1);
  }
  if (!RegExp(r'^[0-9.,]+$').hasMatch(s)) return double.nan;
  final parts = s.split(d);
  if (parts.length > 2) return double.nan;
  final intPart = parts[0];
  final frac = parts.length == 2 ? parts[1] : null;
  if (frac != null && !RegExp(r'^\d+$').hasMatch(frac)) return double.nan;
  String digits;
  if (intPart.contains(g)) {
    final grouped = RegExp('^[1-9]\\d{0,2}(${RegExp.escape(g)}\\d{3})+\$');
    if (!grouped.hasMatch(intPart)) return double.nan;
    digits = intPart.replaceAll(g, '');
  } else if (RegExp(r'^\d*$').hasMatch(intPart)) {
    digits = intPart;
  } else {
    return double.nan;
  }
  if (digits.isEmpty && frac == null) return double.nan;
  final v = double.parse('${neg ? '-' : ''}${digits.isEmpty ? '0' : digits}${frac == null ? '' : '.$frac'}');
  return v.isFinite ? v : double.nan;
}

/// Boş ya da geçersiz → null.
double? tryParseDecimal(String? raw, String lang) {
  final v = parseDecimal(raw, lang);
  return v == null || v.isNaN ? null : v;
}

/// Doğrulama: null = geçerli sayı.
DecimalIssue? checkDecimal(String? raw, String lang) {
  final v = parseDecimal(raw, lang);
  if (v == null) return DecimalIssue.empty;
  return v.isNaN ? DecimalIssue.invalid : null;
}

/// Girdi kutusu için yazım: dilin ondalık işareti, binlik işareti yok (yeniden
/// okunur kalsın), en çok [maxDecimals] hane.
String formatDecimalInput(num? n, String lang, {int maxDecimals = 4}) {
  if (n == null || n.isNaN || n.isInfinite) return '';
  var s = n.toStringAsFixed(maxDecimals);
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  if (s == '-0') s = '0';
  return lang == 'en' ? s : s.replaceAll('.', ',');
}
