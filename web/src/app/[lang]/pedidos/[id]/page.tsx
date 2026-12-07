import { Suspense } from "react";
import Link from "next/link";
import { ArrowLeft, MessageSquare, Paperclip, Printer, Star } from "lucide-react";
import { brand } from "@/config/brand";
import { data } from "@/data";
import type { OrderDetail } from "@/data/types";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { qtyShort } from "@/i18n/labels";
import { cx } from "@/lib/cx";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { OrderTimeline } from "@/components/trade/order-timeline";
import { RouteStrip } from "@/components/trade/route-strip";
import { VerificationMark } from "@/components/trade/supplier-badge";
import { portOf } from "@/lib/ports";
import { OrderActions } from "@/components/orders/order-actions";
import { OrderLive } from "@/components/orders/order-live";
import { orderUi } from "@/components/orders/flow";
import { quoteNumber } from "@/lib/quote-number";
import { lineAmount, subtotalOf } from "@/lib/money";

/** Bozuk yüzde kodlaması (/pedidos/%E0%A4%A) URIError ile hata ekranına düşmesin → ham değer (bulunamadı). */
const safeDecode = (s: string) => {
  try {
    return decodeURIComponent(s);
  } catch {
    return s;
  }
};

export async function generateMetadata() {
  return { title: getDict(await getLang()).order.title };
}

export default async function OrderPage({ params }: PageProps<"/[lang]/pedidos/[id]">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-4 pb-6 lg:px-6 lg:pt-6">
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="space-y-3">
            <Skeleton className="h-5 w-24" />
            <Skeleton className="h-32 w-full" />
            <Skeleton className="h-20 w-full" />
            <Skeleton className="h-72 w-full" />
          </Loading>
        }
      >
        <Order lang={lang} t={t} params={params} />
      </Suspense>
    </div>
  );
}

async function Order({ lang, t, params }: { lang: Lang; t: Dict; params: PageProps<"/[lang]/pedidos/[id]">["params"] }) {
  const { id } = await params;
  const db = data();
  const d = await db.getOrder(safeDecode(id));
  const to = t.order;
  const back = (
    <Link href={`/${lang}/pedidos`} className="-my-[13px] inline-flex items-center gap-1 py-[13px] text-sm font-semibold text-sea lg:my-0 lg:py-0 hover:underline">
      <ArrowLeft aria-hidden className="size-4" />
      {to.back}
    </Link>
  );
  if (!d) {
    return (
      <>
        {back}
        <EmptyState className="mt-3" titleAs="h1" title={to.notFound} text={to.notFoundHint} />
      </>
    );
  }
  const { order: o, quote: q, counterpart: c } = d;
  const role = d.viewer_role;
  const f = fmt(lang);
  const ports = await db.listPorts();
  const balance = Math.max(0, Math.round((o.total_usd - o.paid_usd) * 100) / 100);
  const pending = d.payments.filter((p) => !p.confirmed_at);
  const ui = orderUi(role, o.status, { pendingPayments: pending.length, balance, reviewed: Boolean(d.review) });
  const next =
    ui.confirmPayments && !ui.supplierStep
      ? to.next.confirmPending
      : ui.review
        ? to.next.review
        : to.next[role][o.status];
  const orig = q ? portOf(ports, q.origin_port) : null;
  const dest = q?.dest_port ? portOf(ports, q.dest_port) : null;
  const ref = quoteNumber(o.quote_id);
  const transit = d.transit_days;
  const pct = o.total_usd > 0 ? Math.min(100, (o.paid_usd / o.total_usd) * 100) : 0;

  return (
    <>
      <OrderLive orderId={o.id} />
      {back}

      {/* ── başlık: numara, karşı taraf, tutarlar ── */}
      <header className="mt-2 rounded-box border border-line bg-paper">
        <div className="flex flex-wrap items-start justify-between gap-3 px-4 pt-3 pb-3">
          <div className="min-w-0">
            <div className="flex flex-wrap items-baseline gap-x-3 gap-y-1">
              <h1 className="t-head t-data text-[24px] leading-7">{o.number}</h1>
              <StatusChip status={o.status} label={to.status[o.status]} />
            </div>
            <p className="mt-1 flex flex-wrap items-center gap-x-2 text-sm">
              <span className="text-ink-3-text">{to.counterpart[role]}</span>
              <span className="font-semibold">{c.name}</span>
              <VerificationMark status={c.verification} t={t.supplier} compact />
              <span className="t-data text-xs text-ink-2">{[c.city, c.region].filter((x, i, a) => x && a.indexOf(x) === i).join(", ")}</span>
            </p>
            <p className="t-data mt-0.5 text-xs text-ink-3-text">
              {fill(to.created, { date: f.date(o.created_at) })} · {fill(to.quoteRef, { ref })}
            </p>
          </div>
          <div className="flex flex-wrap gap-2">
            <Link href={`/${lang}/pedidos/${o.id}/imprimir`} className={buttonClass({ variant: "quiet", size: "sm" })}>
              <Printer aria-hidden className="size-4" />
              {to.print}
            </Link>
            <Link href={`/${lang}/mensajes/${o.conversation_id}`} className={buttonClass({ variant: "secondary", size: "sm" })}>
              <MessageSquare aria-hidden className="size-4" />
              {to.openChat}
            </Link>
          </div>
        </div>
        <dl className="t-data grid grid-cols-3 border-t border-line">
          {[
            [to.totalLabel, f.usd(o.total_usd), "total"],
            [to.paidLabel, f.usd(o.paid_usd), "paid"],
            [to.balance, f.usd(balance), "balance"],
          ].map(([k, v, key], i) => (
            <div key={key} className={cx("px-4 py-2.5", i > 0 && "border-l border-line")} data-amount={key}>
              <dt className="text-xs text-ink-3-text">{k}</dt>
              <dd className={cx("text-[17px] font-semibold sm:text-[20px]", key === "balance" && balance > 0 && o.status !== "cancelled" && "text-ink")}>{v}</dd>
            </div>
          ))}
        </dl>
        <div aria-hidden className="h-1.5 w-full overflow-hidden rounded-b-box bg-ground">
          <div className="h-full bg-sea" style={{ width: `${pct}%` }} />
        </div>
      </header>

      {/* ── çizelge ── */}
      <section aria-label={fill(to.progress, { n: o.number })} className="mt-4 rounded-box border border-line bg-paper px-4 py-4">
        <OrderTimeline number={o.number} status={o.status} events={d.events} lang={lang} t={to} />
      </section>

      <div className="mt-4 grid gap-4 lg:grid-cols-[minmax(0,1fr)_380px]">
        <div className="flex min-w-0 flex-col gap-4">
          {o.status !== "delivered" || ui.review ? (
            <OrderActions
              orderId={o.id}
              number={o.number}
              role={role}
              status={o.status}
              ui={ui}
              balance={balance}
              pendingPayments={pending}
              nextText={next}
              brandName={brand.name}
              lang={lang}
              t={{ order: to, errors: t.errors, common: t.common }}
            />
          ) : null}

          {q && <Items d={d} lang={lang} t={t} />}
          <History d={d} lang={lang} t={t} />
          <Payments d={d} lang={lang} t={t} />
        </div>

        <aside className="flex min-w-0 flex-col gap-4">
          {/* rota + koşullar */}
          {q && orig && (
            <section aria-labelledby="o-terms" className="rounded-box border border-line bg-paper px-4 py-3">
              <h2 id="o-terms" className="t-head text-[15px]">
                {to.terms}
              </h2>
              {dest && transit != null ? (
                <RouteStrip
                  origin={orig}
                  dest={dest}
                  days={transit}
                  t={t.route}
                  days_t={t.common.days}
                  lang={lang}
                  className="mt-2"
                />
              ) : (
                <p className="t-data mt-2 text-sm">
                  {orig.name} {orig.code} → {dest ? `${dest.name} ${dest.code}` : "—"}
                  <span className="block text-xs text-ink-3-text">{to.transitUnknown}</span>
                </p>
              )}
              <dl className="t-data mt-3 grid grid-cols-[auto_1fr] gap-x-4 gap-y-1 text-sm">
                <dt className="text-ink-3-text">{t.quote.incoterm}</dt>
                <dd className="font-semibold">{q.incoterm}</dd>
                <dt className="text-ink-3-text">{to.lead}</dt>
                <dd>{plural(lang, q.lead_time_days, t.common.days)}</dd>
                <dt className="text-ink-3-text">{t.quote.volume}</dt>
                <dd>{f.cbm3(q.total_cbm)}</dd>
                <dt className="text-ink-3-text">{to.paymentTerms}</dt>
                <dd>{q.payment_terms || "—"}</dd>
              </dl>
            </section>
          )}

          {/* sevkiyat */}
          <section aria-labelledby="o-ship" className="rounded-box border border-line bg-paper px-4 py-3">
            <h2 id="o-ship" className="t-head text-[15px]">
              {to.shipping}
            </h2>
            {o.vessel || o.bl_number ? (
              <dl className="t-data mt-2 grid grid-cols-[auto_1fr] gap-x-4 gap-y-1 text-sm" data-shipping>
                <dt className="text-ink-3-text">{to.vessel}</dt>
                <dd className="font-semibold">{o.vessel ?? "—"}</dd>
                <dt className="text-ink-3-text">{to.bl}</dt>
                <dd className="font-semibold">{o.bl_number ?? "—"}</dd>
              </dl>
            ) : (
              <p className="mt-1 text-sm text-ink-2">{to.noShipping}</p>
            )}
          </section>

          {/* değerlendirme */}
          {d.review && (
            <section aria-labelledby="o-rev" className="rounded-box border border-line bg-paper px-4 py-3">
              <h2 id="o-rev" className="t-head text-[15px]">
                {role === "buyer" ? to.review.yours : to.review.received}
              </h2>
              <p className="mt-1 flex items-center gap-0.5" aria-label={fill(to.review.stars.other, { n: d.review.rating })}>
                {[1, 2, 3, 4, 5].map((n) => (
                  <Star key={n} aria-hidden className={cx("size-4", n <= d.review!.rating ? "fill-tag text-tag-deep" : "text-ink-3")} />
                ))}
                <span className="t-data ml-1.5 text-sm font-semibold">{fill(to.review.stars.other, { n: d.review.rating })}</span>
              </p>
              {d.review.comment && <p className="mt-1 text-sm text-ink-2">{d.review.comment}</p>}
            </section>
          )}

          {role === "buyer" && (
            <p className="rounded-box border border-line bg-paper px-4 py-3 text-xs text-ink-2">
              {fill(to.pay.platformNote, { brand: brand.name })}{" "}
              <Link href={`/${lang}/ayuda/pagos`} className="font-semibold text-sea underline-offset-2 hover:underline">
                {to.pay.guide} →
              </Link>
            </p>
          )}
        </aside>
      </div>
    </>
  );
}

function StatusChip({ status, label }: { status: string; label: string }) {
  return (
    <span
      data-order-status={status}
      className={cx(
        "t-data inline-flex h-6 items-center rounded-tag border px-2 text-[13px] font-semibold",
        status === "delivered" && "border-ok/50 bg-paper text-ok-ink",
        status === "cancelled" && "border-signal/50 bg-paper text-signal-ink",
        status !== "delivered" && status !== "cancelled" && "border-sea/30 bg-sea-wash text-sea-deep",
      )}
    >
      {label}
    </span>
  );
}

/** Teklif kalemleri — proforma tablosu (m³ sütunlu). */
function Items({ d, lang, t }: { d: OrderDetail; lang: Lang; t: Dict }) {
  const q = d.quote!;
  const f = fmt(lang);
  const subtotal = subtotalOf(q); // RPC toplamından (DB ile aynı; kayan nokta 1 sent ayrışıyordu)
  return (
    <section aria-labelledby="o-items" className="overflow-hidden rounded-box border border-ink-3 bg-paper">
      <h2 id="o-items" className="t-head border-b border-line px-4 py-2.5 text-[15px]">
        {t.order.items}
      </h2>
      <div className="overflow-x-auto">
        <table className="t-data w-full min-w-[320px] text-[13px]">
          <thead>
            <tr className="text-xs text-ink-3-text">
              <th scope="col" className="w-8 px-4 pt-2 pb-1 text-left font-normal">#</th>
              <th scope="col" className="px-2 pt-2 pb-1 text-left font-normal">{t.quote.item}</th>
              <th scope="col" className="px-2 pt-2 pb-1 text-right font-normal">{t.quote.qty}</th>
              <th scope="col" className="hidden px-2 pt-2 pb-1 text-right font-normal sm:table-cell">{t.quote.unitPrice}</th>
              <th scope="col" className="hidden px-2 pt-2 pb-1 text-right font-normal sm:table-cell">m³</th>
              <th scope="col" className="px-4 pt-2 pb-1 text-right font-normal">{t.quote.amount}</th>
            </tr>
          </thead>
          <tbody>
            {q.items.map((it, i) => (
              <tr key={it.id} className="border-t border-line align-baseline">
                <td className="px-4 py-1.5 text-ink-3-text">{i + 1}</td>
                <td className="px-2 py-1.5">
                  {it.description}
                  <span className="block text-xs text-ink-3-text sm:hidden">
                    {f.usd(it.unit_price_usd)} · {f.cbm3(it.cbm)}
                  </span>
                </td>
                <td className="px-2 py-1.5 text-right whitespace-nowrap">{qtyShort(lang, t.units, it.unit, it.qty)}</td>
                <td className="hidden px-2 py-1.5 text-right sm:table-cell">{f.usd(it.unit_price_usd)}</td>
                <td className="hidden px-2 py-1.5 text-right sm:table-cell">{f.dec2(it.cbm)}</td>
                <td className="px-4 py-1.5 text-right whitespace-nowrap">{f.usd(lineAmount(it.qty, it.unit_price_usd))}</td>
              </tr>
            ))}
          </tbody>
          <tfoot>
            {q.freight_usd > 0 && (
              <>
                <tr className="border-t border-line">
                  <th scope="row" colSpan={3} className="px-4 py-1 text-left font-normal text-ink-2">{t.quote.subtotal}</th>
                  <td colSpan={2} className="hidden sm:table-cell" />
                  <td className="px-4 py-1 text-right">{f.usd(subtotal)}</td>
                </tr>
                <tr>
                  <th scope="row" colSpan={3} className="px-4 py-1 text-left font-normal text-ink-2">{t.quote.freight}</th>
                  <td colSpan={2} className="hidden sm:table-cell" />
                  <td className="px-4 py-1 text-right">{f.usd(q.freight_usd)}</td>
                </tr>
              </>
            )}
            <tr className="border-t-2 border-ink">
              <th scope="row" colSpan={3} className="px-4 py-2 text-left text-sm font-semibold">
                {fill(t.quote.total, { incoterm: `${q.incoterm} ${q.incoterm === "FOB" || q.incoterm === "EXW" ? q.origin_port : (q.dest_port ?? "")}`.trim() })}
              </th>
              <td className="hidden px-2 py-2 text-right sm:table-cell" />
              <td className="hidden px-2 py-2 text-right text-sm sm:table-cell">{f.dec2(q.total_cbm)}</td>
              <td className="px-4 py-2 text-right text-sm font-semibold whitespace-nowrap">{f.usd(q.total_usd)}</td>
            </tr>
          </tfoot>
        </table>
      </div>
      {q.notes && (
        <p className="border-t border-line px-4 py-2 text-xs text-ink-2">
          <span className="text-ink-3-text">{t.quote.notes}: </span>
          {q.notes}
        </p>
      )}
    </section>
  );
}

/** Olaylar (en yeni üstte): durum, tarih-saat, not, ek. */
function History({ d, lang, t }: { d: OrderDetail; lang: Lang; t: Dict }) {
  const f = fmt(lang);
  const events = [...d.events].reverse();
  return (
    <section aria-labelledby="o-hist" className="rounded-box border border-line bg-paper">
      <h2 id="o-hist" className="t-head border-b border-line px-4 py-2.5 text-[15px]">
        {t.order.history}
      </h2>
      <ol className="divide-y divide-line" data-history>
        {events.map((e) => {
          const url = e.attachment_path ? d.attachment_urls[e.attachment_path] : null;
          return (
            <li key={e.id} className="grid grid-cols-[92px_minmax(0,1fr)] gap-x-3 px-4 py-2 sm:grid-cols-[120px_minmax(0,1fr)]">
              <time dateTime={e.created_at} className="t-data text-xs text-ink-3-text">
                {f.dateShort(e.created_at)} · {f.time(e.created_at)}
              </time>
              <div className="min-w-0 text-sm">
                <p className={cx("font-semibold", e.status === "cancelled" && "text-signal-ink")}>{t.order.status[e.status]}</p>
                {e.note && <p className="text-ink-2 [overflow-wrap:anywhere]">{e.note}</p>}
                {e.status === "shipped" && (d.order.vessel || d.order.bl_number) && (
                  <p className="t-data text-xs text-ink-2">
                    {t.order.vessel} {d.order.vessel ?? "—"} · {t.order.bl} {d.order.bl_number ?? "—"}
                  </p>
                )}
                {url && (
                  <a
                    href={url}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="mt-0.5 inline-flex items-center gap-1 text-xs font-semibold text-sea underline-offset-2 hover:underline"
                  >
                    <Paperclip aria-hidden className="size-3.5" />
                    {t.order.attachment} · {e.attachment_path!.split("/").pop()!.replace(/^[a-z0-9]+-/, "")}
                  </a>
                )}
              </div>
            </li>
          );
        })}
      </ol>
    </section>
  );
}

function Payments({ d, lang, t }: { d: OrderDetail; lang: Lang; t: Dict }) {
  const f = fmt(lang);
  const tp = t.order.pay;
  return (
    <section aria-labelledby="o-pay" className="rounded-box border border-line bg-paper">
      <h2 id="o-pay" className="t-head border-b border-line px-4 py-2.5 text-[15px]">
        {t.order.payments}
      </h2>
      {d.payments.length === 0 ? (
        <p className="px-4 py-3 text-sm text-ink-2">{tp.none}</p>
      ) : (
        <ul className="divide-y divide-line" data-payments>
          {d.payments.map((p) => (
            <li key={p.id} className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-0.5 px-4 py-2">
              <p className="t-data min-w-0 text-sm">
                <span className="font-semibold">{f.usd(p.amount_usd)}</span>
                <span className="text-ink-2"> · {tp.methods[p.method]}</span>
                {p.reference && <span className="text-ink-2"> · {fill(tp.ref, { ref: p.reference })}</span>}
                <span className="block text-xs text-ink-3-text">
                  {fill(tp.reportedOn, { date: f.date(p.reported_at) })}
                  {p.proof_url && (
                    <>
                      {" · "}
                      <a href={p.proof_url} target="_blank" rel="noopener noreferrer" className="font-semibold text-sea underline-offset-2 hover:underline">
                        {tp.proofLink}
                      </a>
                    </>
                  )}
                </span>
              </p>
              <p className={cx("t-data text-xs font-semibold", p.confirmed_at ? "text-ok-ink" : "text-tag-deep")}>
                {p.confirmed_at ? fill(tp.confirmedOn, { date: f.dateShort(p.confirmed_at) }) : tp.pendingConfirm}
              </p>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}
