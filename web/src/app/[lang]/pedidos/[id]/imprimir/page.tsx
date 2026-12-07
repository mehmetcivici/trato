import { Suspense } from "react";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { brand } from "@/config/brand";
import { data, getContext } from "@/data";
import type { CompanySummary } from "@/data/types";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fmt } from "@/i18n/format";
import { fill, plural } from "@/i18n/l10n";
import { unitShort } from "@/i18n/labels";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { portOf } from "@/lib/ports";
import { PrintButton } from "@/components/orders/print-button";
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
  return { title: getDict(await getLang()).printDoc.title };
}

/**
 * Yazdırılabilir sipariş özeti (A4). Ekranda kâğıt görünümü + "Imprimir"; yazdırmada kabuk
 * (üst çubuk, alt gezinme) gizlenir. Ayrı PDF kitaplığı yok: tarayıcının "PDF olarak kaydet"i.
 */
const PRINT_CSS = `
@page { size: A4; margin: 14mm 14mm 16mm; }
@media print {
  html, body { background: #fff !important; }
  body > header, body > nav, body > a, [data-no-print] { display: none !important; }
  main#main { padding: 0 !important; }
  [data-print-wrap] { padding: 0 !important; max-width: none !important; }
  [data-print-sheet] { border: 0 !important; padding: 0 !important; width: auto !important; min-height: 0 !important; }
  [data-print-sheet] tr, [data-print-sheet] section { break-inside: avoid; }
  a { text-decoration: none !important; }
}`;

export default async function PrintOrderPage({ params }: PageProps<"/[lang]/pedidos/[id]/imprimir">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div data-print-wrap className="mx-auto max-w-[900px] px-4 pt-4 pb-24 lg:pt-6">
      <style>{PRINT_CSS}</style>
      <Suspense
        fallback={
          <Loading label={t.common.loading}>
            <Skeleton className="h-[900px] w-full" />
          </Loading>
        }
      >
        <Sheet lang={lang} t={t} params={params} />
      </Suspense>
    </div>
  );
}

async function Sheet({ lang, t, params }: { lang: Lang; t: Dict; params: PageProps<"/[lang]/pedidos/[id]/imprimir">["params"] }) {
  const { id } = await params;
  const db = data();
  const [d, ctx, ports] = await Promise.all([db.getOrder(safeDecode(id)), getContext(), db.listPorts()]);
  const tp = t.printDoc;
  if (!d || !d.quote) {
    return <EmptyState title={t.order.notFound} text={t.order.notFoundHint} />;
  }
  const { order: o, quote: q } = d;
  const f = fmt(lang);
  const me = ctx.company as CompanySummary | null;
  const supplier = d.viewer_role === "supplier" ? me : d.counterpart;
  const buyer = d.viewer_role === "buyer" ? me : d.counterpart;
  const orig = portOf(ports, q.origin_port);
  const dest = q.dest_port ? portOf(ports, q.dest_port) : null;
  const subtotal = subtotalOf(q); // RPC toplamından (DB ile aynı)
  const balance = Math.max(0, Math.round((o.total_usd - o.paid_usd) * 100) / 100);
  const ref = quoteNumber(o.quote_id);
  const party = (label: string, c: CompanySummary | null) => (
    <div className="min-w-0">
      <p className="text-xs text-ink-3-text">{label}</p>
      <p className="font-semibold">{c?.name ?? "—"}</p>
      <p className="t-data text-xs text-ink-2">
        {[c?.city, c?.region].filter((x, i, a) => x && a.indexOf(x) === i).join(", ")}
        {c?.country ? ` · ${c.country === "TR" ? "Türkiye" : "Venezuela"}` : ""}
      </p>
    </div>
  );
  const terms: [string, string][] = [
    [tp.incoterm, q.incoterm],
    [tp.origin, `${orig.name} (${orig.code})`],
    [tp.dest, dest ? `${dest.name} (${dest.code})` : "—"],
    [tp.lead, plural(lang, q.lead_time_days, t.common.days)],
    [tp.validity, `${ref} · ${fill(t.quote.validUntil, { date: f.date(q.valid_until) })}`],
    [tp.payment, q.payment_terms || "—"],
  ];

  return (
    <>
      <div data-no-print className="mb-3 flex flex-wrap items-center justify-between gap-3">
        <Link href={`/${lang}/pedidos/${o.id}`} className="-my-[13px] inline-flex items-center gap-1 py-[13px] text-sm font-semibold text-sea lg:my-0 lg:py-0 hover:underline">
          <ArrowLeft aria-hidden className="size-4" />
          {tp.back}
        </Link>
        <div className="flex items-center gap-3">
          <p className="hidden text-xs text-ink-2 sm:block">{tp.hint}</p>
          <PrintButton label={tp.print} />
        </div>
      </div>

      <article data-print-sheet className="rounded-box border border-line bg-paper px-5 py-6 text-[13px] leading-[18px] sm:px-10 sm:py-10">
        <header className="flex flex-wrap items-start justify-between gap-4 border-b-2 border-ink pb-3">
          <div>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={brand.logoPath} alt={brand.name} className="h-6 w-auto" />
            <h1 className="t-head mt-3 text-[20px] leading-6">{tp.title}</h1>
          </div>
          <dl className="t-data grid grid-cols-[auto_auto] gap-x-4 gap-y-0.5 text-right">
            <dt className="text-ink-3-text">{tp.number}</dt>
            <dd className="text-[15px] font-semibold">{o.number}</dd>
            <dt className="text-ink-3-text">{tp.date}</dt>
            <dd>{f.date(o.created_at)}</dd>
            <dt className="text-ink-3-text">{tp.status}</dt>
            <dd>{t.order.status[o.status]}</dd>
          </dl>
        </header>

        <section className="grid grid-cols-2 gap-6 border-b border-line py-3">
          {party(tp.supplier, supplier)}
          {party(tp.buyer, buyer)}
        </section>

        <section className="border-b border-line py-3">
          <dl className="grid grid-cols-2 gap-x-6 gap-y-1.5 sm:grid-cols-3">
            {terms.map(([k, v], i) => (
              <div key={k} className={i === terms.length - 1 ? "col-span-2 sm:col-span-3" : undefined}>
                <dt className="text-xs text-ink-3-text">{k}</dt>
                <dd className="t-data">{v}</dd>
              </div>
            ))}
          </dl>
        </section>

        <table className="t-data mt-3 w-full border-collapse">
          <thead>
            <tr className="border-b border-ink text-xs text-ink-3-text">
              <th scope="col" className="w-8 py-1 text-left font-normal">{tp.line}</th>
              <th scope="col" className="py-1 text-left font-normal">{t.quote.item}</th>
              <th scope="col" className="py-1 pl-2 text-right font-normal">{t.quote.qty}</th>
              <th scope="col" className="py-1 pl-2 text-right font-normal">{t.quote.unitPrice}</th>
              <th scope="col" className="py-1 pl-2 text-right font-normal">{tp.cbm}</th>
              <th scope="col" className="py-1 pl-2 text-right font-normal">{t.quote.amount}</th>
            </tr>
          </thead>
          <tbody>
            {q.items.map((it, i) => (
              <tr key={it.id} className="border-b border-line align-baseline">
                <td className="py-1.5 text-ink-3-text">{i + 1}</td>
                <td className="py-1.5 pr-2">{it.description}</td>
                <td className="py-1.5 pl-2 text-right whitespace-nowrap">
                  {Number.isInteger(it.qty) ? f.int(it.qty) : f.dec2(it.qty)} {unitShort(t.units, it.unit)}
                </td>
                <td className="py-1.5 pl-2 text-right">{f.usd(it.unit_price_usd)}</td>
                <td className="py-1.5 pl-2 text-right">{f.dec2(it.cbm)}</td>
                <td className="py-1.5 pl-2 text-right whitespace-nowrap">{f.usd(lineAmount(it.qty, it.unit_price_usd))}</td>
              </tr>
            ))}
          </tbody>
          <tfoot>
            <tr>
              <th scope="row" colSpan={4} className="pt-2 text-left font-normal text-ink-2">{t.quote.subtotal}</th>
              <td className="pt-2 pl-2 text-right">{f.dec2(q.total_cbm)}</td>
              <td className="pt-2 pl-2 text-right">{f.usd(subtotal)}</td>
            </tr>
            {q.freight_usd > 0 && (
              <tr>
                <th scope="row" colSpan={5} className="py-0.5 text-left font-normal text-ink-2">{t.quote.freight}</th>
                <td className="py-0.5 pl-2 text-right">{f.usd(q.freight_usd)}</td>
              </tr>
            )}
            <tr className="border-t-2 border-ink">
              <th scope="row" colSpan={5} className="py-1.5 text-left text-[14px] font-semibold">
                {fill(t.quote.total, { incoterm: `${q.incoterm} ${q.incoterm === "FOB" || q.incoterm === "EXW" ? q.origin_port : (q.dest_port ?? "")}`.trim() })}
              </th>
              <td className="py-1.5 pl-2 text-right text-[14px] font-semibold whitespace-nowrap">{f.usd(q.total_usd)}</td>
            </tr>
            <tr>
              <th scope="row" colSpan={5} className="py-0.5 text-left font-normal text-ink-2">{tp.paid}</th>
              <td className="py-0.5 pl-2 text-right">{f.usd(o.paid_usd)}</td>
            </tr>
            <tr>
              <th scope="row" colSpan={5} className="py-0.5 text-left font-semibold">{tp.balance}</th>
              <td className="py-0.5 pl-2 text-right font-semibold">{f.usd(balance)}</td>
            </tr>
          </tfoot>
        </table>

        {(o.vessel || o.bl_number) && (
          <section className="mt-4 border-t border-line pt-2">
            <h2 className="text-xs text-ink-3-text">{tp.shipping}</h2>
            <p className="t-data">
              {[
                o.vessel && `${t.order.vessel}: ${o.vessel}`,
                o.bl_number && `${t.order.bl}: ${o.bl_number}`,
              ]
                .filter(Boolean)
                .join(" · ")}
            </p>
          </section>
        )}

        {q.notes && (
          <section className="mt-3 border-t border-line pt-2">
            <h2 className="text-xs text-ink-3-text">{tp.notes}</h2>
            <p className="whitespace-pre-line">{q.notes}</p>
          </section>
        )}

        <footer className="mt-8 border-t border-line pt-2 text-[11px] leading-[15px] text-ink-2">
          <p>{fill(tp.disclaimer, { brand: brand.name, ref })}</p>
          <p className="t-data mt-0.5 text-ink-3-text">{fill(tp.generated, { date: f.date(new Date()) })}</p>
        </footer>
      </article>
    </>
  );
}
