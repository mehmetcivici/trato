/** Para yuvarlama — veritabanıyla aynı: `round(qty * unit_price, 2)` (numeric, yarım yukarı). */
export function lineAmount(qty: number, unitPrice: number): number {
  // toPrecision(12): 5.015 → 501.49999999999994 kayan nokta hatasını temizler, sonra yarım yukarı
  return Math.round(Number((qty * unitPrice * 100).toPrecision(12))) / 100;
}

/** Teklif ara toplamı RPC toplamından: DB `total_usd = Σ round(qty×fiyat, 2) + freight_usd` (triggers.sql). */
export function subtotalOf(q: { total_usd: number; freight_usd: number }): number {
  return Math.round((q.total_usd - q.freight_usd) * 100) / 100;
}
