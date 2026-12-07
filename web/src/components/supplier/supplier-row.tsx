/* eslint-disable @next/next/no-img-element -- logolar yüklemeden önce küçültülür */
import Link from "next/link";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { responseTime } from "@/i18n/labels";
import { publicUrl } from "@/data/storage";
import type { SupplierDirectoryRow } from "@/data/types";
import { cx } from "@/lib/cx";
import { VerificationMark } from "@/components/trade/supplier-badge";

/** Logo kutusu; logo yoksa adın baş harfleri düz `ground` zeminde (çizim/ikon yok). */
export function SupplierLogo({ name, path, className }: { name: string; path: string | null; className?: string }) {
  if (path) return <img src={publicUrl("company", path)} alt="" loading="lazy" className={cx("shrink-0 rounded-box border border-line bg-paper object-cover", className)} />;
  const initials = name
    .split(/\s+/)
    .filter((w) => /^\p{L}/u.test(w))
    .slice(0, 2)
    .map((w) => w[0])
    .join("")
    .toLocaleUpperCase("tr");
  return (
    <span aria-hidden className={cx("t-narrow flex shrink-0 items-center justify-center rounded-box border border-line bg-ground font-semibold text-ink-2", className)}>
      {initials}
    </span>
  );
}

/** Dizin satırı: ad + doğrulama, konum, ürün sayısı, kategoriler, yanıt süresi, puan, ihracat yılı, termin. */
export function SupplierRow({
  s,
  lang,
  t,
  categoryNames,
}: {
  s: SupplierDirectoryRow;
  lang: Lang;
  t: Pick<Dict, "supplier" | "vitrine" | "common">;
  categoryNames: string[];
}) {
  const f = fmt(lang);
  const rt = responseTime(t.supplier, s.avg_response_minutes);
  const facts = [
    plural(lang, s.product_count, t.vitrine.products),
    rt,
    s.rating_avg != null ? `${f.dec1(s.rating_avg)}/5 · ${plural(lang, s.rating_count, t.supplier.ratingCount)}` : null,
    s.export_since ? fill(t.supplier.exportsSince, { y: s.export_since }) : null,
    s.min_lead_time_days != null ? fill(t.vitrine.minLead, { d: plural(lang, s.min_lead_time_days, t.common.days) }) : null,
  ].filter(Boolean) as string[];
  return (
    <article className="relative flex w-full min-w-0 gap-3 rounded-box border border-line bg-paper p-3 hover:border-ink-3 sm:p-4">
      <SupplierLogo name={s.name} path={s.logo_path} className="size-12 text-base sm:size-14" />
      <div className="min-w-0 flex-1">
        <div className="flex flex-wrap items-center gap-x-2 gap-y-0.5">
          <h2 className="min-w-0 text-[15px] leading-5 font-semibold">
            <Link href={`/${lang}/proveedores/${s.slug}`} className="after:absolute after:inset-0 hover:underline">
              {s.name}
            </Link>
          </h2>
          <VerificationMark status={s.verification} t={t.supplier} />
        </div>
        <p className="t-data text-xs text-ink-3-text">
          {[s.city, s.region].filter((x, i, a) => x && a.indexOf(x) === i).join(", ")}
          {categoryNames.length > 0 && <> · {categoryNames.join(", ")}</>}
        </p>
        <p className="t-data mt-1.5 flex flex-wrap gap-x-3 gap-y-0.5 text-sm text-ink-2">
          {facts.map((x) => (
            <span key={x}>{x}</span>
          ))}
        </p>
      </div>
    </article>
  );
}
