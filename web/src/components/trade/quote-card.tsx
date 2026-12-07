import type { ReactNode } from "react";
import Link from "next/link";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { qtyShort } from "@/i18n/labels";
import type { CompanyKind, QuoteWithItems } from "@/data/types";
import { cx } from "@/lib/cx";
import { quoteNumber } from "@/lib/quote-number";
import { waLink } from "@/lib/share";
import { lineAmount, subtotalOf } from "@/lib/money";
import { buttonClass } from "@/components/ui/button";

/**
 * İmza öge 4 — Teklif kartı. Sohbet içinde proforma gibi duran kalem tablosu;
 * kabul/ret düğmeleri kartın içinde (`actions`, istemci bileşeni olarak verilir).
 */
export function QuoteCard({
  quote,
  viewerRole,
  lang,
  t,
  units,
  days_t,
  orderHref,
  actions,
  className,
}: {
  quote: QuoteWithItems;
  viewerRole: CompanyKind;
  lang: Lang;
  t: Dict["quote"];
  units: Dict["units"];
  days_t: Dict["common"]["days"];
  orderHref?: string;
  actions?: ReactNode;
  className?: string;
}) {
  const f = fmt(lang);
  // Ara toplam RPC toplamından (DB: Σ round(qty×fiyat, 2) + navlun); kayan noktayla toplamak 1 sent ayrışıyordu
  const subtotal = subtotalOf(quote);
  const statusText =
    quote.status === "sent" ? (viewerRole === "buyer" ? t.status.sent : t.status.sentSupplier) : t.status[quote.status];
  const ref = quoteNumber(quote.id);
  const incotermPlace = `${quote.incoterm} ${quote.incoterm === "FOB" || quote.incoterm === "EXW" ? quote.origin_port : (quote.dest_port ?? "")}`.trim();
  // WhatsApp özeti (BRIEF §1.8): numara, kalemler, toplam, geçerlilik — şirket/kişi bilgisi yok
  const shareHref = waLink(
    fill(t.shareText, {
      ref,
      lines: quote.items
        .slice(0, 5)
        .map((i) => `${i.description} × ${qtyShort(lang, units, i.unit, i.qty)}`)
        .concat(quote.items.length > 5 ? ["…"] : [])
        .join("; "),
      incoterm: incotermPlace,
      total: f.usd(quote.total_usd),
      date: f.date(quote.valid_until),
    }),
  );
  const meta: [string, string][] = [
    [t.incoterm, quote.incoterm],
    [t.route, `${quote.origin_port} → ${quote.dest_port ?? "—"}`],
    [t.lead, plural(lang, quote.lead_time_days, days_t)],
    [t.volume, f.cbm(quote.total_cbm)],
    [t.payment, quote.payment_terms || "—"],
  ];
  return (
    <section
      aria-label={`${t.title} ${ref}`}
      className={cx("w-full min-w-0 overflow-hidden rounded-box border border-ink-3 bg-paper", className)}
    >
      <header className="flex flex-wrap items-baseline justify-between gap-x-3 gap-y-1 border-b border-line px-3 py-2.5 sm:px-4">
        <p className="flex items-baseline gap-2">
          <span className="t-head text-[15px]">{t.title}</span>
          <span className="t-data text-xs text-ink-3-text">{ref}</span>
        </p>
        <p className="t-data text-xs text-ink-2">{fill(t.validUntil, { date: f.date(quote.valid_until) })}</p>
      </header>

      <dl className="t-data grid grid-cols-2 gap-x-4 gap-y-1.5 border-b border-line px-3 py-2.5 text-xs sm:grid-cols-4 sm:px-4">
        {meta.map(([k, v], i) => (
          <div key={k} className={cx("min-w-0", i === meta.length - 1 && "col-span-2 sm:col-span-4")}>
            <dt className="text-ink-3-text">{k}</dt>
            <dd className="text-[13px] text-ink">{v}</dd>
          </div>
        ))}
      </dl>

      <div className="overflow-x-auto">
        <table className="t-data w-full min-w-[300px] text-[13px]">
          <thead>
            <tr className="text-xs text-ink-3-text">
              <th scope="col" className="px-3 pt-2 pb-1 text-left font-normal sm:pl-4">{t.item}</th>
              <th scope="col" className="px-2 pt-2 pb-1 text-right font-normal">{t.qty}</th>
              <th scope="col" className="hidden px-2 pt-2 pb-1 text-right font-normal sm:table-cell">{t.unitPrice}</th>
              <th scope="col" className="px-3 pt-2 pb-1 text-right font-normal sm:pr-4">{t.amount}</th>
            </tr>
          </thead>
          <tbody>
            {quote.items.map((it) => (
              <tr key={it.id} className="border-t border-line align-baseline">
                <td className="px-3 py-1.5 sm:pl-4">
                  {it.description}
                  <span className="block text-xs text-ink-3-text sm:hidden">
                    {f.usd(it.unit_price_usd)}
                  </span>
                </td>
                <td className="px-2 py-1.5 text-right whitespace-nowrap">{qtyShort(lang, units, it.unit, it.qty)}</td>
                <td className="hidden px-2 py-1.5 text-right sm:table-cell">{f.usd(it.unit_price_usd)}</td>
                <td className="px-3 py-1.5 text-right whitespace-nowrap sm:pr-4">{f.usd(lineAmount(it.qty, it.unit_price_usd))}</td>
              </tr>
            ))}
          </tbody>
          <tfoot>
            {quote.freight_usd > 0 && (
              <>
                <tr className="border-t border-line">
                  <th scope="row" colSpan={2} className="px-3 py-1 text-left font-normal text-ink-2 sm:pl-4">{t.subtotal}</th>
                  <td className="hidden sm:table-cell" />
                  <td className="px-3 py-1 text-right sm:pr-4">{f.usd(subtotal)}</td>
                </tr>
                <tr>
                  <th scope="row" colSpan={2} className="px-3 py-1 text-left font-normal text-ink-2 sm:pl-4">{t.freight}</th>
                  <td className="hidden sm:table-cell" />
                  <td className="px-3 py-1 text-right sm:pr-4">{f.usd(quote.freight_usd)}</td>
                </tr>
              </>
            )}
            <tr className="border-t-2 border-ink">
              <th scope="row" colSpan={2} className="px-3 py-2 text-left text-sm font-semibold sm:pl-4">
                {fill(t.total, { incoterm: incotermPlace })}
              </th>
              <td className="hidden sm:table-cell" />
              <td className="px-3 py-2 text-right text-sm font-semibold whitespace-nowrap sm:pr-4">{f.usd(quote.total_usd)}</td>
            </tr>
          </tfoot>
        </table>
      </div>

      {quote.notes && (
        <p className="border-t border-line px-3 py-2 text-xs text-ink-2 sm:px-4">
          <span className="text-ink-3-text">{t.notes}: </span>
          {quote.notes}
        </p>
      )}

      <footer className="flex flex-wrap items-center justify-between gap-3 border-t border-line bg-ground px-3 py-2.5 sm:px-4">
        <p
          className={cx(
            "t-narrow text-sm font-semibold",
            quote.status === "accepted" && "text-ok-ink",
            (quote.status === "declined" || quote.status === "withdrawn" || quote.status === "expired") && "text-ink-2",
          )}
        >
          {statusText}
          {quote.status === "accepted" && quote.order_number && (
            <>
              {" · "}
              {orderHref ? (
                <Link href={orderHref} className="underline underline-offset-2 hover:text-sea-deep">
                  {fill(t.order, { n: quote.order_number })}
                </Link>
              ) : (
                fill(t.order, { n: quote.order_number })
              )}
            </>
          )}
        </p>
        <a href={shareHref} target="_blank" rel="noopener noreferrer" className={buttonClass({ variant: "quiet", size: "sm" })}>
          {t.share}
        </a>
        {actions}
      </footer>
    </section>
  );
}
