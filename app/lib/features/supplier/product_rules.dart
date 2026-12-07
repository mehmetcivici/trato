/// Ticari koşul formu kuralları — saf işlevler (birim testli). Web'deki
/// `components/supplier/product-rules.ts` ile aynı: dile duyarlı ondalık okuma,
/// kademe sırası (miktar artan, fiyat azalan), ilk kademe = MOQ.
///
/// Bağlayıcı doğrulama veritabanındadır (kısıtlar + RLS); burası kullanıcıya
/// kaydetmeden önce neyin eksik olduğunu söyler.
library;

import 'package:flutter/foundation.dart';

import '../../core/numbers.dart';
import '../../domain/catalog_admin.dart';

// Sayı okuma ortak kurala bağlı (`core/numbers.dart`): belirsiz girdi NaN.
export '../../core/numbers.dart' show parseDecimal;

const maxTiers = 10;

/// Formda gösterim: dilin ondalık ayırıcısı, binlik ayırıcı yok (yeniden okunur kalsın).
String formatInput(num? n, String lang) => formatDecimalInput(n, lang);

enum TierIssue { qty, price, orderQty, orderPrice, firstMoq }

enum TermsIssue { moq, leadTime, needTier, tooMany }

@immutable
class TierRow {
  const TierRow(this.qty, this.price);
  final String qty;
  final String price;
  bool get isBlank => qty.trim().isEmpty && price.trim().isEmpty;
}

/// Kademeleri sırayla denetler: miktar artan, fiyat azalan, ilk kademe = MOQ.
/// Tamamen boş satırlar atlanır.
Map<int, List<TierIssue>> checkTiers(List<TierRow> tiers, double? moq, String lang) {
  final out = <int, List<TierIssue>>{};
  ({double q, double p})? prev;
  var first = true;
  for (var i = 0; i < tiers.length; i++) {
    final row = tiers[i];
    if (row.isBlank) continue;
    final q = parseDecimal(row.qty, lang);
    final p = parseDecimal(row.price, lang);
    final issues = <TierIssue>[];
    final qOk = q != null && q.isFinite && q > 0;
    final pOk = p != null && p.isFinite && p > 0;
    if (!qOk) issues.add(TierIssue.qty);
    if (!pOk) issues.add(TierIssue.price);
    if (qOk) {
      if (first && moq != null && moq.isFinite && moq > 0 && q != moq) issues.add(TierIssue.firstMoq);
      if (prev != null && q <= prev.q) issues.add(TierIssue.orderQty);
    }
    if (prev != null && pOk && p >= prev.p) issues.add(TierIssue.orderPrice);
    if (issues.isNotEmpty) out[i] = issues;
    if (q != null && p != null && q.isFinite && p.isFinite) prev = (q: q, p: p);
    first = false;
  }
  return out;
}

@immutable
class TermsValidation {
  const TermsValidation(this.fields, this.tiers);
  final Set<TermsIssue> fields;
  final Map<int, List<TierIssue>> tiers;
  bool get ok => fields.isEmpty && tiers.isEmpty;
}

/// MOQ (>0), termin (0–365 tam gün), en az bir ve en çok [maxTiers] kademe.
TermsValidation validateTerms({
  required String moq,
  required String leadTime,
  required List<TierRow> tiers,
  required String lang,
}) {
  final f = <TermsIssue>{};
  final m = parseDecimal(moq, lang);
  if (m == null || !m.isFinite || m <= 0 || m >= 1e10) f.add(TermsIssue.moq);
  final lt = parseDecimal(leadTime, lang);
  if (lt == null || !lt.isFinite || lt != lt.roundToDouble() || lt < 0 || lt > 365) f.add(TermsIssue.leadTime);
  final filled = tiers.where((r) => !r.isBlank).length;
  if (filled == 0) f.add(TermsIssue.needTier);
  if (filled > maxTiers) f.add(TermsIssue.tooMany);
  return TermsValidation(f, checkTiers(tiers, m, lang));
}

/// Doğrulanmış form → kayıt girdisi.
ProductTerms termsFrom({
  required String moq,
  required String leadTime,
  required List<TierRow> tiers,
  required String lang,
}) => ProductTerms(
  moq: parseDecimal(moq, lang)!,
  leadTimeDays: parseDecimal(leadTime, lang)!.round(),
  tiers: [
    for (final t in tiers)
      if (!t.isBlank) (minQty: parseDecimal(t.qty, lang)!, priceUsd: parseDecimal(t.price, lang)!),
  ],
);

/// Kademenin ilk kademeye göre indirimi (%); indirim yoksa null.
double? tierDiscountPct(double firstPrice, double price) =>
    firstPrice > 0 && price < firstPrice ? (1 - price / firstPrice) * 100 : null;
