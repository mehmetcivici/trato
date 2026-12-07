/** Teklif numarası (web + Flutter aynı: app/lib/domain/models.dart `shortNumber`): "COT-" + kimliğin ilk 6 hanesi, büyük harf. */
export function quoteNumber(id: string): string {
  return `COT-${id.replace(/-/g, "").slice(0, 6).toUpperCase()}`;
}
