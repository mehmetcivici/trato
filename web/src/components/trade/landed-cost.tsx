import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { qtyShort, unitShort, type UnitCode } from "@/i18n/labels";
import type { LandedCost } from "@/data/types";
import { cx } from "@/lib/cx";

/**
 * İndirilmiş maliyet dökümü — `estimate_landed_cost` çıktısını olduğu gibi gösterir, hesap yapmaz.
 * USD + Bs., her yerde "tahmini". Vergi dayanağı/aralığı, birim maliyet aralığı, güven düzeyleri ve
 * navlunun referans niteliği sakin bir notla gösterilir. Paketleme verisi yoksa navlun "sin dato".
 */
export function LandedCostBreakdown({
  lc,
  unit,
  hsChapter,
  portName,
  lang,
  t,
  units,
  days_t,
  busy = false,
  className,
}: {
  lc: LandedCost;
  unit: UnitCode;
  hsChapter: string;
  portName: string;
  lang: Lang;
  t: Dict["landed"];
  units: Dict["units"];
  days_t: Dict["common"]["days"];
  busy?: boolean;
  className?: string;
}) {
  const f = fmt(lang);
  const conf = (c: string | null | undefined) => (c ? (t.confidenceLevels as Record<string, string>)[c] ?? c : null);
  const freightKnown = lc.freight_usd != null && lc.freight_included !== false;
  const insBase = lc.goods_usd + (lc.freight_usd ?? 0);
  const ins = insBase > 0 ? (lc.insurance_usd / insBase) * 100 : 0;
  const feePct = lc.customs_fee_pct ?? (lc.cif_usd > 0 ? (lc.customs_fee_usd / lc.cif_usd) * 100 : 0);
  const ch = lc.hs_chapter ?? hsChapter;
  const basis =
    lc.duty_basis === "hs" && lc.duty_hs_prefix
      ? fill(t.dutyBasisHs, { prefix: lc.duty_hs_prefix })
      : lc.duty_basis === "default"
        ? t.dutyBasisDefault
        : fill(t.dutyBasisChapter, { ch });
  const range =
    lc.duty_range_low != null && lc.duty_range_high != null && lc.duty_range_low !== lc.duty_range_high
      ? fill(t.dutyRange, { low: f.dec1(lc.duty_range_low), high: f.pct(lc.duty_range_high) })
      : null;

  // Navlun dökümü: tam konteynerler FCL + artan hacim LCL (arka uç 20261206000004). Eski çıktıda döküm yoksa containers.
  const freightDetail = () => {
    if (lc.basis !== "fcl") return fill(t.freightLcl, { cbm: f.cbm2(lc.cbm) });
    const full = lc.fcl_containers ?? lc.containers;
    const rest = lc.lcl_cbm ?? 0;
    return rest > 0 ? fill(t.freightMixed, { n: f.int(full), cbm: f.cbm2(rest) }) : fill(t.freightFcl, { n: f.int(full) });
  };
  const rows: { k: string; d?: string; v: number | null; strong?: boolean; rule?: boolean; title?: string }[] = [
    { k: t.goods, d: fill(t.goodsDetail, { qty: qtyShort(lang, units, unit, lc.qty), price: f.usd(lc.unit_price_usd) }), v: lc.goods_usd },
    {
      k: t.freight,
      d: !freightKnown ? undefined : freightDetail(),
      v: freightKnown ? lc.freight_usd : null,
    },
    { k: t.insurance, d: freightKnown ? f.pct(Math.round(ins * 100) / 100) : undefined, v: lc.insurance_usd },
    { k: t.cif, v: lc.cif_usd, strong: true, rule: true },
    { k: t.dutyShort, d: [basis, f.pct(lc.duty_pct), range].filter(Boolean).join(" · "), v: lc.duty_usd },
    { k: t.feeShort, d: f.pct(Math.round(feePct * 100) / 100), v: lc.customs_fee_usd, title: t.feeLong },
    { k: t.iva, d: f.pct(lc.iva_pct), v: lc.iva_usd },
  ];
  const lo = lc.per_unit_usd_low;
  const hi = lc.per_unit_usd_high;
  const showRange = lo != null && hi != null && Math.abs(hi - lo) >= 0.005;

  return (
    <div className={cx("min-w-0", busy && "opacity-60 transition-opacity", className)} aria-busy={busy || undefined}>
      <p className="t-data flex flex-wrap gap-x-3 text-sm text-ink-2">
        {freightKnown && <span>{plural(lang, lc.cartons, t.cartons, { n: f.int(lc.cartons) })}</span>}
        {freightKnown && <span>{f.cbm2(lc.cbm)}</span>}
        <span>
          {lc.origin_port} → {lc.dest_port}
          {lc.transit_days ? ` · ${t.transit} ${plural(lang, lc.transit_days, days_t)}` : ""}
        </span>
      </p>
      <table className="t-data mt-2 w-full text-sm">
        <caption className="sr-only">{fill(t.title, { port: portName })}</caption>
        <thead className="sr-only">
          <tr>
            <th scope="col">{t.concept}</th>
            <th scope="col">{t.usd}</th>
          </tr>
        </thead>
        <tbody>
          {rows.map((r) => (
            <tr key={r.k} className={cx("align-baseline", r.rule ? "border-t border-ink-3" : "border-t border-line")}>
              <th scope="row" className={cx("py-1.5 pr-3 text-left", r.strong ? "font-semibold" : "font-normal")} title={r.title}>
                {r.k}
                {r.title && <sup className="ml-0.5 text-ink-3-text">*</sup>}
                {r.d && <span className="ml-2 font-normal text-ink-3-text">{r.d}</span>}
              </th>
              <td className={cx("py-1.5 text-right whitespace-nowrap", r.strong && "font-semibold", r.v == null && "text-ink-3-text")}>
                {r.v == null ? t.freightMissing : f.usd(r.v)}
              </td>
            </tr>
          ))}
          <tr className="border-t-2 border-ink align-baseline">
            <th scope="row" className="pt-2 pr-3 text-left text-[15px] font-semibold">
              {fill(t.total, { port: portName })}
            </th>
            <td className="pt-2 text-right text-[15px] font-semibold whitespace-nowrap">{f.usd(lc.total_usd)}</td>
          </tr>
          {lc.total_ves != null && (
            <tr className="align-baseline">
              <td />
              <td className="pb-1 text-right whitespace-nowrap text-ink-2">{f.ves(lc.total_ves)}</td>
            </tr>
          )}
        </tbody>
      </table>
      <div className="mt-2 flex flex-wrap items-center justify-between gap-x-4 gap-y-2 border-t border-line pt-3">
        <span className="text-sm font-medium">{fill(t.perUnit, { unit: units[unit]?.one ?? unitShort(units, unit) })}</span>
        <span className="flex flex-wrap items-baseline justify-end gap-x-3 gap-y-1">
          <span className="notch-tag t-data bg-tag py-1 pr-2.5 pl-4 text-[17px] font-bold">≈ {f.usd(lc.per_unit_usd)}</span>
          {lc.per_unit_ves != null && <span className="t-data text-sm text-ink-2">{f.ves(lc.per_unit_ves)}</span>}
        </span>
        {showRange && (
          <p className="t-data w-full text-right text-xs text-ink-2" title={t.perUnitRangeLabel}>
            {fill(t.perUnitRange, { low: f.usd(lo!), high: f.usd(hi!) })}
          </p>
        )}
      </div>
      <ul className="mt-3 space-y-1 text-xs leading-4 text-ink-2">
        {!freightKnown && <li className="font-medium text-ink">{t.noFreight}</li>}
        {/* 7 Ara 2026: platform taşıma hizmeti vermez; navlun firmaların kendi ayarlayacağı gönderim için tahmindir */}
        {freightKnown && <li className="font-medium text-ink">{t.freightOwn}</li>}
        <li className="t-data flex flex-wrap gap-x-3">
          {conf(lc.duty_confidence) && <span>
              {t.dutyShort} · {fill(t.confidence, { c: conf(lc.duty_confidence)! })}
            </span>}
          {freightKnown && lc.freight_as_of && (
            <span>{fill(t.freightRef, { date: f.date(lc.freight_as_of), c: conf(lc.freight_confidence) ?? "—" })}</span>
          )}
        </li>
        {freightKnown && lc.freight_confidence === "low" && <li>{t.freightNote}</li>}
        <li>
          <sup>*</sup> {t.feeLong}
        </li>
        <li>{lc.fx_rate != null && lc.fx_at ? fill(t.note, { rate: f.dec2(lc.fx_rate), date: f.date(lc.fx_at) }) : t.noteNoFx}</li>
      </ul>
    </div>
  );
}
