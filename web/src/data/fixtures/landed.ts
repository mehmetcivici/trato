/**
 * YALNIZ SABİT VERİ İÇİN: `estimate_landed_cost` RPC'sinin yerine geçen hesap.
 * Gerçek hesap veritabanındadır (BRIEF §1.1); Supabase uygulaması bu dosyayı kullanmaz,
 * RPC'yi çağırır. Formül BRIEF'teki tanımı izler:
 *   navlun = tam konteynerler FCL (⌊m³ / kullanılabilir m³⌋ × 40HC navlunu)
 *            + artan hacim min(LCL payı = 40HC navlunu / kullanılabilir m³ × artan m³, bir konteyner daha)
 *            (arka uç `private.landed_calc` ile aynı kural; eşik %100 — eski %85 kaldırıldı)
 *   sigorta = %0,5 × (mal + navlun)
 *   CIF     = mal + navlun + sigorta
 *   vergi   = CIF × fasıl oranı
 *   hizmet  = CIF × %1 (tasa por servicio de aduana)
 *   IVA     = (CIF + vergi + hizmet) × %16
 *   toplam  = CIF + vergi + hizmet + IVA
 */
import type { LandedCost, PortCode, PriceTier, Product } from "../types";
import { dutyRates, freightRates, fx } from "./catalog";

const r2 = (n: number) => Math.round(n * 100) / 100;
const r4 = (n: number) => Math.round(n * 10_000) / 10_000;

export const INSURANCE_PCT = 0.5;

export function tierPrice(tiers: PriceTier[], qty: number): number {
  if (tiers.length === 0) throw new RangeError("no_price_tiers: tierPrice needs at least one tier");
  const sorted = [...tiers].sort((a, b) => a.min_qty - b.min_qty);
  let price = sorted[0].unit_price_usd;
  for (const t of sorted) if (qty >= t.min_qty) price = t.unit_price_usd;
  return price;
}

export function estimate(
  product: Product,
  tiers: PriceTier[],
  qtyIn: number,
  destPort: PortCode,
  fxAt: string,
): LandedCost {
  const qty = Math.max(qtyIn, product.moq);
  const unit_price_usd = tierPrice(tiers, qty);
  const goods_usd = r2(qty * unit_price_usd);
  const upc = product.units_per_carton ?? 1;
  const cartons = Math.ceil(qty / upc);
  const cbm = r4(cartons * (product.carton_cbm ?? 0));

  const rate =
    freightRates.find((f) => f.origin === product.fob_port && f.dest === destPort) ??
    freightRates.find((f) => f.dest === destPort) ??
    freightRates[0];
  // private.landed_calc (20261206000004) ile birebir: containers = kapladığı 40HC yeri (tavan, en az 1);
  // artanın LCL bedeli bir konteyneri tutarsa ya da aşarsa tam konteyner sayılır.
  let full = Math.floor(cbm / rate.usable_cbm);
  let rest = r4(cbm - full * rate.usable_cbm);
  let freight_lcl_usd = r2((rate.usd / rate.usable_cbm) * rest);
  if (rest > 0 && freight_lcl_usd >= rate.usd) {
    full += 1;
    rest = 0;
    freight_lcl_usd = 0;
  }
  const containers = cbm > 0 ? Math.max(Math.ceil(cbm / rate.usable_cbm), 1) : 0;
  const freight_fcl_usd = r2(full * rate.usd);
  const fcl = full >= 1;
  const freight_usd = r2(freight_fcl_usd + freight_lcl_usd);
  const insurance_usd = r2(((goods_usd + freight_usd) * INSURANCE_PCT) / 100);
  const cif_usd = r2(goods_usd + freight_usd + insurance_usd);

  const chapter = (product.hs_code ?? "").slice(0, 2);
  const duty = dutyRates[chapter] ?? { ad_valorem_pct: 15, iva_pct: 16, customs_fee_pct: 1 };
  const duty_usd = r2((cif_usd * duty.ad_valorem_pct) / 100);
  const customs_fee_usd = r2((cif_usd * duty.customs_fee_pct) / 100);
  const iva_usd = r2(((cif_usd + duty_usd + customs_fee_usd) * duty.iva_pct) / 100);
  const total_usd = r2(cif_usd + duty_usd + customs_fee_usd + iva_usd);
  const per_unit_usd = r4(total_usd / qty);

  return {
    qty,
    unit_price_usd,
    goods_usd,
    cartons,
    cbm,
    basis: fcl ? "fcl" : "lcl",
    containers,
    fcl_containers: full,
    lcl_cbm: rest,
    freight_fcl_usd,
    freight_lcl_usd,
    freight_usd,
    insurance_usd,
    cif_usd,
    duty_pct: duty.ad_valorem_pct,
    duty_usd,
    customs_fee_usd,
    iva_pct: duty.iva_pct,
    iva_usd,
    total_usd,
    per_unit_usd,
    fx_rate: fx.rate,
    fx_at: fxAt,
    total_ves: r2(total_usd * fx.rate),
    per_unit_ves: r2(per_unit_usd * fx.rate),
    transit_days: rate.transit_days,
    origin_port: product.fob_port,
    dest_port: destPort,
  };
}
