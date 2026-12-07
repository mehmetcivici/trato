import Link from "next/link";
import { BadgeCheck, Clock3 } from "lucide-react";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill, l10n, plural } from "@/i18n/l10n";
import { responseTime } from "@/i18n/labels";
import type { SupplierDirectoryRow, VerificationStatus } from "@/data/types";
import { cx } from "@/lib/cx";

export function VerificationMark({
  status,
  t,
  compact = false,
  className,
}: {
  status: VerificationStatus;
  t: Dict["supplier"];
  /** Yalnız simge (ad yanında); metin ekran okuyucuya kalır. */
  compact?: boolean;
  className?: string;
}) {
  const label = t.verification[status];
  if (status === "verified") {
    return (
      <span className={cx("inline-flex shrink-0 items-center gap-1 text-ok-ink", className)} title={label}>
        <BadgeCheck aria-hidden className="size-4" />
        <span className={compact ? "sr-only" : "t-narrow text-xs font-semibold"}>{label}</span>
      </span>
    );
  }
  if (compact) return null;
  return (
    <span className={cx("t-narrow inline-flex shrink-0 items-center gap-1 text-xs text-ink-2", className)}>
      {status === "pending" && <Clock3 aria-hidden className="size-3.5" />}
      {label}
    </span>
  );
}

/** Kart içi: "Denizli Havlu Tekstil ✓ · ~1 h" */
export function SupplierLine({
  name,
  verification,
  avgResponseMinutes,
  t,
  className,
  href,
}: {
  name: string;
  verification: VerificationStatus;
  avgResponseMinutes: number | null;
  t: Dict["supplier"];
  className?: string;
  /** Tedarikçi vitrini (/[lang]/proveedores/[slug]); kart bağlantısının üstünde tıklanır. */
  href?: string;
}) {
  const rt = responseTime(t, avgResponseMinutes);
  return (
    <p className={cx("flex min-w-0 items-center gap-1 text-xs text-ink-2", className)}>
      {href ? (
        <Link href={href} className="relative z-[1] truncate hover:text-ink hover:underline">
          {name}
        </Link>
      ) : (
        <span className="truncate">{name}</span>
      )}
      <VerificationMark status={verification} t={t} compact />
      {rt && <span className="sr-only">· {rt}</span>}
    </p>
  );
}

/** Ürün sayfası tedarikçi kutusu: doğrulama, yanıt süresi, puan, ihracat yılı, sertifikalar. */
export function SupplierBadge({
  supplier,
  t,
  lang,
  portName,
  showAbout = true,
  className,
  href,
}: {
  supplier: SupplierDirectoryRow;
  t: Dict["supplier"];
  lang: Lang;
  portName?: string;
  showAbout?: boolean;
  className?: string;
  /** Tedarikçi vitrini bağlantısı (ad üzerinde) */
  href?: string;
}) {
  const f = fmt(lang);
  const rt = responseTime(t, supplier.avg_response_minutes);
  const rows: [string, string][] = [];
  rows.push([t.location, [supplier.city, supplier.region].filter((x, i, a) => x && a.indexOf(x) === i).join(", ")]);
  if (supplier.founded_year) rows.push([t.founded, String(supplier.founded_year)]);
  if (supplier.employees_range) rows.push([t.employees, supplier.employees_range]);
  if (portName) rows.push([t.mainPort, portName]);
  if (supplier.certifications.length) rows.push([t.certifications, supplier.certifications.join(" · ")]);
  return (
    <section className={cx("min-w-0", className)}>
      <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
        <p className="t-head min-w-0 text-[17px] leading-6">
          {href ? (
            <Link href={href} className="hover:underline">
              {supplier.name}
            </Link>
          ) : (
            supplier.name
          )}
        </p>
        <VerificationMark status={supplier.verification} t={t} />
      </div>
      <p className="t-data mt-1 flex flex-wrap gap-x-3 text-sm text-ink-2">
        <span className={cx(!rt && "text-ink-3-text")}>{rt ?? t.noResponseData}</span>
        <span>
          {supplier.rating_avg != null
            ? fill(t.rating, { r: f.dec1(supplier.rating_avg), n: plural(lang, supplier.rating_count, t.ratingCount) })
            : t.noRating}
        </span>
        {supplier.export_since && <span>{fill(t.exportsSince, { y: supplier.export_since })}</span>}
      </p>
      <dl className="t-data mt-3 grid grid-cols-[auto_1fr] gap-x-4 gap-y-1 border-t border-line pt-3 text-sm">
        {rows.map(([k, v]) => (
          <div key={k} className="contents">
            <dt className="text-ink-3-text">{k}</dt>
            <dd className="min-w-0 text-ink">{v}</dd>
          </div>
        ))}
      </dl>
      {showAbout && l10n(supplier.about, lang) && <p className="mt-3 text-sm text-ink-2">{l10n(supplier.about, lang)}</p>}
    </section>
  );
}
