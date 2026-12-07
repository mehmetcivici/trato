import Link from "next/link";
import { data } from "@/data";
import type { MyRfq } from "@/data/types";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { qtyShort } from "@/i18n/labels";
import { cx } from "@/lib/cx";
import { buttonClass } from "@/components/ui/button";
import { EmptyState } from "@/components/ui/states";
import { VerificationMark } from "@/components/trade/supplier-badge";

/** Alıcı için "Todas | Mis solicitudes" sekmeleri (?vista=mias). */
export function RfqTabs({ lang, active, t }: { lang: Lang; active: "all" | "mine"; t: Dict }) {
  const tab = (key: "all" | "mine", href: string) => (
    <Link
      href={href}
      aria-current={active === key ? "page" : undefined}
      className={cx(
        "-mb-px flex h-11 items-center border-b-2 px-1 text-sm font-semibold lg:h-10",
        active === key ? "border-sea text-ink" : "border-transparent text-ink-2 hover:text-ink",
      )}
    >
      {t.rfqReply.tabs[key]}
    </Link>
  );
  return (
    <nav aria-label={t.rfq.title} className="mt-3 flex gap-5 border-b border-line">
      {tab("all", `/${lang}/solicitudes`)}
      {tab("mine", `/${lang}/solicitudes?vista=mias`)}
    </nav>
  );
}

export function RfqStatusChip({ status, t }: { status: MyRfq["status"]; t: Dict["rfqReply"] }) {
  return (
    <span
      className={cx(
        "t-data inline-flex h-5 items-center rounded-tag border px-1.5 text-xs font-semibold",
        status === "open" ? "border-sea/30 bg-sea-wash text-sea-deep" : status === "awarded" ? "border-ok/50 text-ok-ink" : "border-line text-ink-2",
      )}
    >
      {t.status[status]}
    </span>
  );
}

/** Gelen teklifler (taraf: tedarikçi, tutar, durum, konuşma bağlantısı). */
export function RfqQuotes({ rfq, lang, t }: { rfq: MyRfq; lang: Lang; t: Dict }) {
  const f = fmt(lang);
  if (!rfq.quotes.length) return <p className="text-sm text-ink-3-text">{t.rfqReply.noQuotesYet}</p>;
  return (
    <ul className="divide-y divide-line rounded-box border border-line">
      {rfq.quotes.map((q) => (
        <li key={q.id} className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1 px-3 py-2">
          <p className="min-w-0 text-sm">
            <span className="inline-flex items-center gap-1 font-semibold">
              {q.supplier.name}
              <VerificationMark status={q.supplier.verification} t={t.supplier} compact />
            </span>
            <span className="t-data block text-xs text-ink-2">
              {f.usd(q.total_usd)} {q.incoterm} · {f.cbm(q.total_cbm)} · {q.status === "sent" ? t.quote.status.sent : t.quote.status[q.status]}
            </span>
          </p>
          <Link href={`/${lang}/mensajes/${q.conversation_id}`} className={buttonClass({ variant: "secondary", size: "sm" })}>
            {t.rfqReply.openChat}
          </Link>
        </li>
      ))}
    </ul>
  );
}

/** Alıcının kendi talepleri (her durum) + gelen teklif sayısı ve konuşmalar. */
export async function MyRfqs({ lang, t }: { lang: Lang; t: Dict }) {
  const rows = await data().listMyRfqs();
  const f = fmt(lang);
  if (!rows.length)
    return (
      <EmptyState
        className="mt-4"
        title={t.rfqReply.myEmpty}
        action={
          <Link href={`/${lang}/solicitudes/nueva`} className={buttonClass({ variant: "secondary", size: "sm" })}>
            {t.rfq.new}
          </Link>
        }
      />
    );
  return (
    <ul className="mt-4 space-y-3">
      {rows.map((r) => (
        <li key={r.id}>
          <article aria-labelledby={`mr-${r.id}`} className="rounded-box border border-line bg-paper">
            <header className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 border-b border-line px-4 py-2.5">
              <div className="flex min-w-0 flex-wrap items-baseline gap-x-2">
                <h2 id={`mr-${r.id}`} className="text-[15px] font-semibold">
                  <Link href={`/${lang}/solicitudes/${r.id}`} className="hover:text-sea hover:underline">
                    {r.title}
                  </Link>
                </h2>
                <RfqStatusChip status={r.status} t={t.rfqReply} />
              </div>
              <p className="t-data text-xs text-ink-2">
                {qtyShort(lang, t.units, r.unit, r.qty)} → {r.dest_port} · {fill(t.rfqReply.detail.published, { date: f.dateShort(r.created_at) })}
              </p>
            </header>
            <div className="px-4 py-3">
              <p className={cx("t-data mb-2 text-sm font-semibold", r.quotes.length === 0 && "text-ink-3-text")}>
                {r.quotes.length ? plural(lang, r.quotes.length, t.rfqReply.quotesReceived) : t.rfqReply.noQuotesYet}
              </p>
              {r.quotes.length > 0 && <RfqQuotes rfq={r} lang={lang} t={t} />}
            </div>
          </article>
        </li>
      ))}
    </ul>
  );
}
