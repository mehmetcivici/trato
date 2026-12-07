import type { ReactNode } from "react";
import Link from "next/link";
import { BadgeCheck } from "lucide-react";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { qtyShort, relativeTime, unitShort } from "@/i18n/labels";
import type { RfqBoardRow } from "@/data/types";
import { cx } from "@/lib/cx";

/** Talebin kullanıcının dilindeki başlık/ayrıntısı (rfqs.translations), yoksa orijinal. */
export function rfqText(r: RfqBoardRow, lang: Lang) {
  if (r.lang === lang) return { title: r.title, details: r.details, translated: false };
  const tr = r.translations[lang];
  return tr ? { title: tr.title, details: tr.details, translated: true } : { title: r.title, details: r.details, translated: false };
}

const GRID = "md:grid-cols-[minmax(0,1fr)_110px_96px_64px_96px_104px]";
const GRID_ACTION = "md:grid-cols-[minmax(0,1fr)_110px_96px_64px_96px_104px_136px]";

/** Pano sütun başlıkları (masaüstü). RfqRow full ile aynı ızgara. */
export function RfqHeader({ t, className, withAction = false }: { t: Dict["rfq"]; className?: string; /** eylem sütunu (RfqRow `action`) */ withAction?: boolean }) {
  return (
    <div
      aria-hidden
      className={cx(
        "t-data hidden gap-4 border-b border-line px-4 pb-2 text-xs text-ink-3-text md:grid",
        withAction ? GRID_ACTION : GRID,
        className,
      )}
    >
      <span />
      <span className="text-right">{t.qty}</span>
      <span className="text-right">{t.target}</span>
      <span>{t.dest}</span>
      <span>{t.neededBy}</span>
      <span className="text-right">{t.quotesCol}</span>
      {withAction && <span />}
    </div>
  );
}

export function RfqRow({
  rfq,
  categoryName,
  now,
  lang,
  t,
  units,
  variant = "full",
  className,
  href,
  action,
}: {
  rfq: RfqBoardRow;
  categoryName?: string;
  now: Date;
  lang: Lang;
  t: Dict["rfq"];
  units: Dict["units"];
  variant?: "full" | "compact";
  className?: string;
  /** Başlık bağlantısı (talep ayrıntısı) */
  href?: string;
  /** Satır sonu eylemi (tedarikçi "Cotizar" vb.); verilirse ek sütun açılır */
  action?: ReactNode;
}) {
  const f = fmt(lang);
  const txt = rfqText(rfq, lang);
  const qty = qtyShort(lang, units, rfq.unit, rfq.qty);
  const target = rfq.target_price_usd != null ? fill(t.perUnit, { price: f.usd(rfq.target_price_usd), unit: unitShort(units, rfq.unit) }) : "—";
  const quotes = rfq.quote_count > 0 ? plural(lang, rfq.quote_count, t.quotes) : t.noQuotes;
  const who = (
    <span className="inline-flex items-center gap-1">
      {rfq.buyer_region}
      {rfq.buyer_verified && (
        <>
          <BadgeCheck aria-hidden className="size-3.5 text-ok-ink" />
          <span className="sr-only">{t.verifiedBuyer}</span>
        </>
      )}
    </span>
  );

  if (variant === "compact") {
    return (
      <article className={cx("min-w-0 py-2.5", href && "relative", className)}>
        <h3 className="line-clamp-2 text-sm leading-[18px] font-medium">
          {href ? (
            // tüm kart tıklanır (dokunma hedefi ≥ 44 px)
            <Link href={href} className="after:absolute after:inset-0 hover:text-sea hover:underline">
              {txt.title}
            </Link>
          ) : (
            txt.title
          )}
        </h3>
        <p className="t-data mt-1 flex flex-wrap items-center gap-x-2 text-xs text-ink-2">
          <span className="font-semibold text-ink">{qty}</span>
          <span>→ {rfq.dest_port}</span>
          {who}
          <span className="text-ink-3-text">{relativeTime(lang, rfq.created_at, now)}</span>
          <span className={cx(rfq.quote_count === 0 && "text-ink-3-text")}>{quotes}</span>
        </p>
      </article>
    );
  }

  return (
    <article
      className={cx(
        "grid min-w-0 grid-cols-2 gap-x-4 gap-y-1 px-4 py-3 md:items-baseline",
        action ? GRID_ACTION : GRID,
        className,
      )}
    >
      <div className="col-span-2 min-w-0 md:col-span-1">
        {/* Pano satırı sayfa başlığının (h1) hemen altında: h2. Kısa satır ana sayfada bölüm başlığı altında: h3. */}
        <h2 className="text-[15px] leading-5 font-medium">
          {href ? (
            <Link href={href} className="hover:text-sea hover:underline">
              {txt.title}
            </Link>
          ) : (
            txt.title
          )}
        </h2>
        {txt.details && <p className="mt-0.5 line-clamp-2 text-sm text-ink-2 md:line-clamp-1">{txt.details}</p>}
        <p className="t-data mt-1 flex flex-wrap items-center gap-x-2 text-xs text-ink-3-text">
          {categoryName && <span className="text-ink-2">{categoryName}</span>}
          <span className="text-ink-2">{who}</span>
          <span>
            {t.published} {relativeTime(lang, rfq.created_at, now)}
          </span>
        </p>
      </div>
      <p className="t-data text-sm md:text-right">
        <span className="text-xs text-ink-3-text md:sr-only">{t.qty} </span>
        <span className="font-semibold">{qty}</span>
      </p>
      <p className="t-data text-sm md:text-right">
        <span className="text-xs text-ink-3-text md:sr-only">{t.target} </span>
        {target}
      </p>
      <p className="t-data text-sm">
        <span className="text-xs text-ink-3-text md:sr-only">{t.dest} </span>
        {rfq.dest_port}
      </p>
      <p className="t-data text-sm">
        <span className="text-xs text-ink-3-text md:sr-only">{t.neededBy} </span>
        {rfq.needed_by ? f.dateShort(rfq.needed_by) : "—"}
      </p>
      <p className={cx("t-data col-span-2 text-sm md:col-span-1 md:text-right", rfq.quote_count === 0 ? "text-ink-3-text" : "text-ink")}>
        {quotes}
      </p>
      {action && <div className="col-span-2 mt-1 md:col-span-1 md:mt-0 md:self-center md:text-right">{action}</div>}
    </article>
  );
}
