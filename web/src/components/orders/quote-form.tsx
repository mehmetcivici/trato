"use client";

import { useActionState, useId, useMemo, useState, type FormEvent } from "react";
import Link from "next/link";
import { Plus, X } from "lucide-react";
import { sendQuoteAction, type QuoteFormState } from "@/actions/quotes";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import { fill, l10n } from "@/i18n/l10n";
import { qtyShort } from "@/i18n/labels";
import type { Incoterm, Port, QuoteProductOption, RfqBoardRow, Unit } from "@/data/types";
import { cx } from "@/lib/cx";
import { Button, buttonClass } from "@/components/ui/button";
import { Checkbox, Field, Input, InputWithSuffix, Select, Textarea } from "@/components/ui/form";
import { ErrorState } from "@/components/ui/states";
import { VolumeBar } from "@/components/trade/volume-bar";
import { rfqText } from "@/components/trade/rfq-row";
import { parseNum, round2, round3, toInput } from "./num";

const UNITS: Unit[] = ["pcs", "kg", "m2", "m", "set", "box", "ton"];
const INCOTERMS: Incoterm[] = ["EXW", "FOB", "CFR", "CIF"];
export const PAYMENT_PRESETS = ["adv30_bl70", "adv50", "adv100", "lc", "cad", "other"] as const;
type PresetKey = (typeof PAYMENT_PRESETS)[number];

let rowSeq = 0;
const newKey = () => `r${++rowSeq}`;

type Row = {
  key: string;
  product_id: string;
  description: string;
  qty: string;
  unit: Unit;
  price: string;
  cbm: string;
  priceManual: boolean;
  cbmManual: boolean;
};

export type QuoteFormText = Pick<Dict, "quoteForm" | "units" | "errors" | "common">;

/** Kademe fiyatı: miktara uyan en yüksek kademe; MOQ altında ilk kademe. */
function tierPrice(p: QuoteProductOption, qty: number): number | null {
  if (!p.tiers.length) return null;
  let price = p.tiers[0].unit_price_usd;
  for (const t of p.tiers) if (qty >= t.min_qty) price = t.unit_price_usd;
  return price;
}

/** Ambalaja göre m³ (send_quote'un kendi hesabıyla aynı: koli sayısı yukarı yuvarlanır). */
function packCbm(p: QuoteProductOption, qty: number): number | null {
  if (!p.units_per_carton || !p.carton_cbm || !(qty > 0)) return null;
  return round3(Math.ceil(qty / p.units_per_carton) * p.carton_cbm);
}

/**
 * Teklif oluşturma formu (send_quote). Kalem tablosu: kendi ürününden seçince açıklama, birim,
 * miktara göre kademe fiyatı ve m³ dolar (elle değiştirilebilir); serbest kalem de eklenebilir.
 * Canlı toplam (USD, m³) ve 40HC doluluğu. Masaüstünde tablo, dar ekranda kalem kartları.
 */
export function QuoteForm({
  lang,
  conversationId,
  products,
  originPorts,
  destPorts,
  defaultOrigin,
  rfqs,
  initialRfqId,
  today,
  usableCbm,
  buyerPresets,
  t,
}: {
  lang: Lang;
  conversationId: string;
  products: QuoteProductOption[];
  originPorts: Port[];
  destPorts: Port[];
  defaultOrigin: string;
  rfqs: RfqBoardRow[];
  initialRfqId: string | null;
  /** YYYY-MM-DD (sunucudan; hidrasyon farkı olmasın) */
  today: string;
  usableCbm: number;
  /** Ödeme şartı hazır metinleri alıcının dilinde (teklife bu metin yazılır) */
  buyerPresets: Record<PresetKey, string>;
  t: QuoteFormText;
}) {
  const tf = t.quoteForm;
  const f = fmt(lang);
  const uid = useId();
  const [state, action, pending] = useActionState<QuoteFormState, FormData>(sendQuoteAction, { status: "idle" });

  const firstRfq = rfqs.find((r) => r.id === initialRfqId) ?? rfqs[0] ?? null;
  const [rfqId, setRfqId] = useState<string>(firstRfq?.id ?? "");
  const [linkRfq, setLinkRfq] = useState<boolean>(Boolean(firstRfq));
  const rfq = rfqs.find((r) => r.id === rfqId) ?? null;

  // İlk kalemin anahtarı sabit: modül sayacı sunucuda istekler arasında artıyor, istemcide 1'den başlıyor →
  // kalem kimlikleri (label for/id) hidrasyonda uyuşmuyordu. Sonraki kalemler yalnız istemcide eklenir.
  const [rows, setRows] = useState<Row[]>(() => [
    firstRfq
      ? {
          key: "r0",
          product_id: "",
          description: rfqText(firstRfq, "es").title,
          qty: toInput(firstRfq.qty, lang, 2),
          unit: firstRfq.unit,
          price: "",
          cbm: "",
          priceManual: false,
          cbmManual: false,
        }
      : { key: "r0", product_id: "", description: "", qty: "", unit: "pcs", price: "", cbm: "", priceManual: false, cbmManual: false },
  ]);
  const [incoterm, setIncoterm] = useState<Incoterm>("FOB");
  const [origin, setOrigin] = useState(defaultOrigin);
  const [dest, setDest] = useState<string>(firstRfq?.dest_port ?? "VELAG");
  const [freight, setFreight] = useState("");
  const [lead, setLead] = useState("30");
  const [leadManual, setLeadManual] = useState(false);
  const [valid, setValid] = useState(() => addDays(today, 14));
  const [preset, setPreset] = useState<PresetKey>("adv30_bl70");
  const [paymentOther, setPaymentOther] = useState("");
  const [notes, setNotes] = useState("");
  const [local, setLocal] = useState<QuoteFormState | null>(null);

  const byId = useMemo(() => new Map(products.map((p) => [p.id, p])), [products]);
  const cfr = incoterm === "CFR" || incoterm === "CIF";
  const payment = preset === "other" ? paymentOther.trim() : buyerPresets[preset];

  // ── hesap ──
  const parsed = rows.map((r) => {
    const qty = parseNum(r.qty, lang);
    const price = parseNum(r.price, lang);
    const cbm = r.cbm.trim() === "" ? null : parseNum(r.cbm, lang);
    const amount = qty > 0 && price >= 0 ? round2(qty * price) : 0;
    return { qty, price, cbm, amount };
  });
  const subtotal = round2(parsed.reduce((s, p) => s + p.amount, 0));
  const freightN = cfr ? parseNum(freight, lang) || 0 : 0;
  const total = round2(subtotal + freightN);
  const volume = round3(parsed.reduce((s, p) => s + (p.cbm && p.cbm > 0 ? p.cbm : 0), 0));
  const share = (volume / usableCbm) * 100;

  // ── kalem güncelleme ──
  const fillFromProduct = (r: Row, p: QuoteProductOption | undefined, qtyStr: string): Row => {
    if (!p) return r;
    const qty = parseNum(qtyStr, lang);
    const price = tierPrice(p, qty > 0 ? qty : p.moq);
    const cbm = packCbm(p, qty > 0 ? qty : p.moq);
    return {
      ...r,
      price: r.priceManual || price == null ? r.price : toInput(price, lang),
      cbm: r.cbmManual ? r.cbm : cbm == null ? "" : toInput(cbm, lang, 3),
    };
  };
  const syncLead = (next: Row[]) => {
    if (leadManual) return;
    const days = next.map((r) => byId.get(r.product_id)?.lead_time_days ?? 0).filter((d) => d > 0);
    if (days.length) setLead(String(Math.max(...days)));
  };
  const commit = (next: Row[], lead = false) => {
    setRows(next);
    if (lead) syncLead(next);
  };
  const update = (key: string, patch: Partial<Row>) =>
    commit(
      rows.map((r) => {
        if (r.key !== key) return r;
        const n = { ...r, ...patch };
        return "qty" in patch && n.product_id ? fillFromProduct(n, byId.get(n.product_id), n.qty) : n;
      }),
    );
  const pickProduct = (key: string, productId: string) =>
    commit(
      rows.map((r) => {
        if (r.key !== key) return r;
        const p = byId.get(productId);
        if (!p) return { ...r, product_id: "", priceManual: true, cbmManual: true };
        const qty = parseNum(r.qty, lang) > 0 ? r.qty : toInput(p.moq, lang, 2);
        return fillFromProduct(
          { ...r, product_id: p.id, description: l10n(p.title, "es"), unit: p.unit, qty, priceManual: false, cbmManual: false },
          p,
          qty,
        );
      }),
      true,
    );
  const addRow = (productId?: string) => {
    const p = productId ? byId.get(productId) : undefined;
    const base: Row = { key: newKey(), product_id: "", description: "", qty: "", unit: "pcs", price: "", cbm: "", priceManual: false, cbmManual: false };
    const moq = p ? toInput(p.moq, lang, 2) : "";
    const row = p ? fillFromProduct({ ...base, product_id: p.id, description: l10n(p.title, "es"), unit: p.unit, qty: moq }, p, moq) : base;
    commit([...rows, row], true);
  };
  const removeRow = (key: string) => commit(rows.filter((r) => r.key !== key));

  // ── doğrulama + gönderim ──
  function validate(): QuoteFormState | null {
    const fields: QuoteFormState["fields"] = {};
    let item: number | undefined;
    if (!rows.length) fields.items = true;
    parsed.forEach((p, i) => {
      const r = rows[i];
      const ok = r.description.trim() && p.qty > 0 && p.price >= 0 && r.price.trim() !== "" && (p.cbm == null || p.cbm >= 0);
      if (!ok && item == null) item = i + 1;
    });
    if (item != null) fields.items = true;
    if (cfr && !(freightN > 0)) fields.freight = true;
    if (cfr && !dest) fields.dest = true;
    if (!valid || valid < today) fields.valid = true;
    if (!(Number(lead) >= 0) || lead.trim() === "") fields.lead = true;
    if (!payment) fields.payment = true;
    return Object.keys(fields).length ? { status: "error", fields, item } : null;
  }
  function onSubmit(e: FormEvent<HTMLFormElement>) {
    const v = validate();
    setLocal(v);
    if (v) e.preventDefault();
  }
  const shown = local ?? (state.status === "error" ? state : null);
  const fe = shown?.fields ?? {};

  const payload = JSON.stringify({
    quote: {
      incoterm,
      origin_port: origin,
      dest_port: dest || null,
      lead_time_days: Number(lead),
      valid_until: valid,
      payment_terms: payment,
      notes: notes.trim(),
      freight_usd: freightN,
      rfq_id: linkRfq && rfqId ? rfqId : null,
    },
    items: rows.map((r, i) => ({
      product_id: r.product_id || null,
      description: r.description.trim(),
      qty: parsed[i].qty,
      unit: r.unit,
      unit_price_usd: parsed[i].price,
      cbm: parsed[i].cbm,
    })),
  });

  const destName = destPorts.find((p) => p.code === dest)?.name ?? dest;
  const totalLabel = fill(tf.total, { incoterm: `${incoterm} ${incoterm === "FOB" || incoterm === "EXW" ? origin : dest}`.trim() });
  const unusedProducts = products.filter((p) => p.status === "active");

  return (
    <form action={action} onSubmit={onSubmit} noValidate className="pb-28 lg:pb-6">
      <input type="hidden" name="lang" value={lang} />
      <input type="hidden" name="conversation_id" value={conversationId} />
      <input type="hidden" name="payload" value={payload} />

      {/* ── talep bağlantısı ── */}
      {rfqs.length > 0 && (
        <section aria-label={tf.rfqLink} className="mb-4 rounded-box border border-line bg-paper px-3 py-2.5 sm:px-4">
          <Checkbox label={<span className="font-semibold">{tf.rfqLink}</span>} checked={linkRfq} onChange={(e) => setLinkRfq(e.target.checked)} />
          {rfqs.length > 1 && linkRfq && (
            <Select aria-label={tf.rfqLink} value={rfqId} onChange={(e) => setRfqId(e.target.value)} className="mt-2 max-w-xl">
              {rfqs.map((r) => (
                <option key={r.id} value={r.id}>
                  {rfqText(r, lang).title}
                </option>
              ))}
            </Select>
          )}
          {rfq && (
            <p className="mt-1 text-sm">
              <span className="font-medium">{rfqText(rfq, lang).title}</span>
              <span className="t-data text-ink-2">
                {" · "}
                {fill(tf.rfqAsked, { qty: qtyShort(lang, t.units, rfq.unit, rfq.qty), port: rfq.dest_port })}
              </span>
            </p>
          )}
          <p className="mt-0.5 text-xs text-ink-3-text">{tf.rfqLinkHint}</p>
        </section>
      )}

      {/* ── kalemler ── */}
      <section aria-labelledby={`${uid}-items`} className="rounded-box border border-ink-3 bg-paper">
        <header className="flex flex-wrap items-center justify-between gap-2 border-b border-line px-3 py-2.5 sm:px-4">
          <h2 id={`${uid}-items`} className="t-head text-[15px]">
            {tf.items}
          </h2>
          <div className="flex flex-wrap items-center gap-2">
            {unusedProducts.length > 0 && (
              <Select
                aria-label={tf.addProduct}
                value=""
                onChange={(e) => e.target.value && addRow(e.target.value)}
                className="w-56 max-sm:w-full"
              >
                <option value="">{tf.addProduct}…</option>
                {unusedProducts.map((p) => (
                  <option key={p.id} value={p.id}>
                    {l10n(p.title, lang)}
                  </option>
                ))}
              </Select>
            )}
            <Button variant="quiet" onClick={() => addRow()}>
              <Plus aria-hidden className="size-4" />
              {tf.addFree}
            </Button>
          </div>
        </header>

        {products.length === 0 && <p className="border-b border-line px-3 py-2 text-xs text-ink-2 sm:px-4">{tf.noProducts}</p>}

        {/* masaüstü sütun başlıkları */}
        <div
          aria-hidden
          className="t-data hidden grid-cols-[20px_minmax(0,1fr)_92px_96px_108px_80px_104px_32px] gap-2 border-b border-line px-4 py-1.5 text-xs text-ink-3-text md:grid"
        >
          <span>#</span>
          <span>{tf.description}</span>
          <span className="text-right">{tf.qty}</span>
          <span>{tf.unit}</span>
          <span className="text-right">{tf.unitPrice}</span>
          <span className="text-right">{tf.cbm}</span>
          <span className="text-right">{tf.amount}</span>
          <span />
        </div>

        <ol className="divide-y divide-line">
          {rows.map((r, i) => {
            const p = byId.get(r.product_id);
            const pq = parsed[i];
            const list = p ? tierPrice(p, pq.qty > 0 ? pq.qty : p.moq) : null;
            const below = p && pq.qty > 0 && pq.qty < p.moq;
            const rowBad = shown?.item === i + 1;
            const id = `${uid}-r${r.key}`;
            return (
              <li
                key={r.key}
                aria-label={fill(tf.line, { n: i + 1 })}
                className={cx(
                  "grid grid-cols-2 gap-x-2 gap-y-2 px-3 py-3 md:grid-cols-[20px_minmax(0,1fr)_92px_96px_108px_80px_104px_32px] md:items-start md:px-4",
                  rowBad && "bg-signal/5",
                )}
              >
                <p className="t-data col-span-2 flex items-center justify-between text-xs font-semibold text-ink-2 md:col-span-1 md:block md:pt-2.5">
                  <span>
                    <span className="md:hidden">{fill(tf.line, { n: i + 1 })}</span>
                    <span className="max-md:hidden">{i + 1}</span>
                  </span>
                  <button
                    type="button"
                    onClick={() => removeRow(r.key)}
                    aria-label={fill(tf.remove, { n: i + 1 })}
                    className="-m-2.5 flex size-11 items-center justify-center rounded-tag text-ink-2 hover:bg-ground md:hidden"
                  >
                    <X aria-hidden className="size-4" />
                  </button>
                </p>
                <div className="col-span-2 flex min-w-0 flex-col gap-1.5 md:col-span-1">
                  {products.length > 0 && (
                    <>
                      <label htmlFor={`${id}-p`} className="sr-only">
                        {tf.product}
                      </label>
                      {/* Ortak Select: diğer açılır listelerle aynı ok simgesi ve yükseklik (mobil 44 / masaüstü 40). */}
                      <Select
                        id={`${id}-p`}
                        data-f="product"
                        value={r.product_id}
                        onChange={(e) => pickProduct(r.key, e.target.value)}
                      >
                        <option value="">{tf.freeLine}</option>
                        {products.map((x) => (
                          <option key={x.id} value={x.id}>
                            {l10n(x.title, lang)}
                          </option>
                        ))}
                      </Select>
                    </>
                  )}
                  <label htmlFor={`${id}-d`} className="text-xs text-ink-3-text md:sr-only">
                    {tf.description}
                  </label>
                  <Input
                    id={`${id}-d`}
                    data-f="desc"
                    value={r.description}
                    maxLength={500}
                    invalid={rowBad && !r.description.trim()}
                    onChange={(e) => update(r.key, { description: e.target.value })}
                  />
                </div>
                <div className="flex min-w-0 flex-col gap-1">
                  <label htmlFor={`${id}-q`} className="text-xs text-ink-3-text md:sr-only">
                    {tf.qty}
                  </label>
                  <Input
                    id={`${id}-q`}
                    data-f="qty"
                    inputMode="decimal"
                    value={r.qty}
                    invalid={rowBad && !(pq.qty > 0)}
                    onChange={(e) => update(r.key, { qty: e.target.value })}
                    className="t-data text-right"
                  />
                  {below && <span className="t-data text-[11px] leading-3.5 text-signal-ink">{fill(tf.belowMoq, { moq: f.int(p.moq) })}</span>}
                </div>
                <div className="flex min-w-0 flex-col gap-1">
                  <label htmlFor={`${id}-u`} className="text-xs text-ink-3-text md:sr-only">
                    {tf.unit}
                  </label>
                  <Select id={`${id}-u`} data-f="unit" value={r.unit} onChange={(e) => update(r.key, { unit: e.target.value as Unit })}>
                    {UNITS.map((u) => (
                      <option key={u} value={u}>
                        {t.units[u].short}
                      </option>
                    ))}
                  </Select>
                </div>
                <div className="flex min-w-0 flex-col gap-1">
                  <label htmlFor={`${id}-pr`} className="text-xs text-ink-3-text md:sr-only">
                    {tf.unitPrice}
                  </label>
                  <Input
                    id={`${id}-pr`}
                    data-f="price"
                    inputMode="decimal"
                    value={r.price}
                    invalid={rowBad && !(pq.price >= 0 && r.price.trim() !== "")}
                    onChange={(e) => update(r.key, { price: e.target.value, priceManual: true })}
                    className="t-data text-right"
                  />
                  {p && list != null && r.priceManual && Math.abs(list - pq.price) > 1e-9 && (
                    <button
                      type="button"
                      onClick={() => update(r.key, { price: toInput(list, lang), priceManual: false })}
                      className="t-data text-left text-[11px] leading-3.5 text-sea underline-offset-2 hover:underline md:text-right"
                      title={fill(tf.tierHint, { price: f.usd(list) })}
                    >
                      {tf.useList} {f.usd(list)}
                    </button>
                  )}
                </div>
                <div className="flex min-w-0 flex-col gap-1">
                  <label htmlFor={`${id}-c`} className="text-xs text-ink-3-text md:sr-only">
                    {tf.cbm}
                  </label>
                  <Input
                    id={`${id}-c`}
                    data-f="cbm"
                    inputMode="decimal"
                    value={r.cbm}
                    onChange={(e) => update(r.key, { cbm: e.target.value, cbmManual: true })}
                    className="t-data text-right"
                  />
                  {p && p.units_per_carton && p.carton_cbm && (
                    <span className="t-data text-[11px] leading-3.5 text-ink-3-text md:text-right">{r.cbmManual ? tf.cbmManual : tf.cbmAuto}</span>
                  )}
                </div>
                <p className="t-data col-span-2 flex items-baseline justify-between border-t border-dashed border-line pt-2 text-sm md:col-span-1 md:block md:border-0 md:pt-2.5 md:text-right">
                  <span className="text-xs text-ink-3-text md:sr-only">{tf.amount}</span>
                  <span className="font-semibold">{f.usd(pq.amount)}</span>
                </p>
                <button
                  type="button"
                  onClick={() => removeRow(r.key)}
                  aria-label={fill(tf.remove, { n: i + 1 })}
                  className="hidden size-8 items-center justify-center rounded-tag text-ink-2 hover:bg-ground hover:text-signal-ink md:mt-1 md:flex"
                >
                  <X aria-hidden className="size-4" />
                </button>
              </li>
            );
          })}
        </ol>
        {fe.items && (
          <p role="alert" className="border-t border-line px-3 py-2 text-xs text-signal-ink sm:px-4">
            {shown?.item ? fill(tf.errors.item, { n: shown.item }) : tf.errors.items}
          </p>
        )}
      </section>

      <div className="mt-4 grid gap-4 xl:grid-cols-[minmax(0,1fr)_340px]">
        {/* ── koşullar ── */}
        <section aria-labelledby={`${uid}-terms`} className="rounded-box border border-line bg-paper px-3 py-3 sm:px-4">
          <h2 id={`${uid}-terms`} className="t-head text-[15px]">
            {tf.terms}
          </h2>
          <fieldset className="mt-3">
            <legend className="text-sm font-medium">{tf.incoterm}</legend>
            <div className="mt-1 grid grid-cols-4 overflow-hidden rounded-box border border-line">
              {INCOTERMS.map((x) => (
                <label
                  key={x}
                  className={cx(
                    "t-data flex h-11 cursor-pointer items-center lg:h-10 justify-center border-l border-line text-sm font-semibold first:border-l-0 has-[:focus-visible]:outline-2 has-[:focus-visible]:-outline-offset-2 has-[:focus-visible]:outline-sea",
                    incoterm === x ? "bg-ink text-paper" : "bg-paper hover:bg-ground",
                  )}
                >
                  <input type="radio" name={`${uid}-inc`} value={x} checked={incoterm === x} onChange={() => setIncoterm(x)} className="sr-only" />
                  {x}
                </label>
              ))}
            </div>
            <p className="mt-1 text-xs text-ink-3-text">{tf.incotermHints[incoterm]}</p>
          </fieldset>

          <div className="mt-3 grid gap-3 sm:grid-cols-2">
            <Field id={`${uid}-o`} label={tf.origin}>
              <Select id={`${uid}-o`} value={origin} onChange={(e) => setOrigin(e.target.value)}>
                {originPorts.map((p) => (
                  <option key={p.code} value={p.code}>
                    {p.name} · {p.code}
                  </option>
                ))}
              </Select>
            </Field>
            <Field id={`${uid}-de`} label={tf.dest} error={fe.dest ? fill(tf.errors.dest, { incoterm }) : undefined}>
              <Select id={`${uid}-de`} value={dest} onChange={(e) => setDest(e.target.value)} invalid={fe.dest}>
                <option value="">{tf.destAny}</option>
                {destPorts.map((p) => (
                  <option key={p.code} value={p.code}>
                    {p.name} · {p.code}
                  </option>
                ))}
              </Select>
            </Field>
            {cfr && (
              <Field
                id={`${uid}-fr`}
                label={tf.freight}
                hint={fill(tf.freightHint, { port: destName || "—" })}
                error={fe.freight ? fill(tf.errors.freight, { incoterm }) : undefined}
                className="sm:col-span-2"
              >
                <InputWithSuffix
                  id={`${uid}-fr`}
                  suffix="USD"
                  inputMode="decimal"
                  value={freight}
                  onChange={(e) => setFreight(e.target.value)}
                  invalid={fe.freight}
                  className="max-w-60"
                />
              </Field>
            )}
            <Field id={`${uid}-l`} label={tf.lead} error={fe.lead ? tf.errors.lead : undefined}>
              <InputWithSuffix
                id={`${uid}-l`}
                suffix={tf.leadSuffix}
                inputMode="numeric"
                value={lead}
                invalid={fe.lead}
                onChange={(e) => {
                  setLead(e.target.value.replace(/[^\d]/g, ""));
                  setLeadManual(true);
                }}
              />
            </Field>
            <Field id={`${uid}-v`} label={tf.validUntil} error={fe.valid ? tf.errors.valid : undefined}>
              <Input id={`${uid}-v`} type="date" min={today} value={valid} invalid={fe.valid} onChange={(e) => setValid(e.target.value)} className="t-data" />
            </Field>
          </div>

          <fieldset className="mt-4">
            <legend className="text-sm font-medium">{tf.payment}</legend>
            <div className="mt-1 grid gap-1 sm:grid-cols-2">
              {PAYMENT_PRESETS.map((k) => (
                <label
                  key={k}
                  className={cx(
                    "flex min-h-10 cursor-pointer items-center gap-2 rounded-box border px-3 py-1.5 text-sm",
                    preset === k ? "border-sea bg-sea-wash" : "border-line hover:border-ink-3",
                  )}
                >
                  <input type="radio" name={`${uid}-pay`} checked={preset === k} onChange={() => setPreset(k)} className="size-4 accent-sea" />
                  {tf.paymentPresets[k]}
                </label>
              ))}
            </div>
            {preset === "other" && (
              <div className="mt-2">
                <label htmlFor={`${uid}-po`} className="sr-only">
                  {tf.paymentOther}
                </label>
                <Input
                  id={`${uid}-po`}
                  placeholder={tf.paymentOther}
                  value={paymentOther}
                  maxLength={500}
                  invalid={fe.payment}
                  onChange={(e) => setPaymentOther(e.target.value)}
                />
              </div>
            )}
            {fe.payment ? (
              <p role="alert" className="mt-1 text-xs text-signal-ink">
                {tf.errors.payment}
              </p>
            ) : (
              payment &&
              preset !== "other" && <p className="mt-1 text-xs text-ink-3-text">{fill(tf.buyerSees, { text: payment })}</p>
            )}
          </fieldset>

          <Field id={`${uid}-n`} label={tf.notes} hint={tf.notesHint} optional={t.common.optional} className="mt-4">
            <Textarea id={`${uid}-n`} rows={3} maxLength={2000} value={notes} onChange={(e) => setNotes(e.target.value)} className="min-h-20" />
          </Field>
        </section>

        {/* ── özet (proforma alt bloğu) ── */}
        <aside aria-labelledby={`${uid}-sum`} className="h-fit rounded-box border border-ink-3 bg-paper xl:sticky xl:top-4">
          <h2 id={`${uid}-sum`} className="t-head border-b border-line px-3 py-2.5 text-[15px] sm:px-4">
            {tf.summary}
          </h2>
          <dl className="t-data px-3 py-2 text-sm sm:px-4">
            <div className="flex justify-between py-0.5">
              <dt className="text-ink-2">{tf.subtotal}</dt>
              <dd>{f.usd(subtotal)}</dd>
            </div>
            {cfr && (
              <div className="flex justify-between py-0.5">
                <dt className="text-ink-2">{tf.freightLine}</dt>
                <dd>{f.usd(freightN)}</dd>
              </div>
            )}
            <div className="mt-1 flex justify-between border-t-2 border-ink pt-1.5 text-[15px] font-semibold">
              <dt>{totalLabel}</dt>
              <dd aria-live="polite">{f.usd(total)}</dd>
            </div>
            <div className="mt-2 flex justify-between py-0.5">
              <dt className="text-ink-2">{tf.volume}</dt>
              <dd>{f.cbm3(volume)}</dd>
            </div>
          </dl>
          <div className="border-t border-line px-3 py-3 sm:px-4">
            {volume > 0 ? (
              <>
                <VolumeBar
                  capacity={usableCbm}
                  used={volume}
                  label={fill(tf.share, { pct: f.pct(Math.round(share * 10) / 10), cap: f.cbm(usableCbm) })}
                />
                <p className="t-data mt-1.5 text-xs text-ink-2">
                  {volume > usableCbm
                    ? fill(tf.shareMany, { n: Math.ceil(volume / usableCbm) })
                    : fill(tf.share, { pct: f.pct(Math.round(share * 10) / 10), cap: f.cbm(usableCbm) })}
                </p>
              </>
            ) : (
              <p className="text-xs text-ink-3-text">{tf.noVolume}</p>
            )}
          </div>
          {shown?.code && <ErrorState className="mx-3 mb-3 sm:mx-4" title={errorText(t.errors, shown.code)} />}
          <div data-dock className="fixed inset-x-0 bottom-[calc(3.5rem+env(safe-area-inset-bottom))] z-20 flex gap-2 border-t border-line bg-paper px-4 py-2.5 lg:static lg:border-t lg:px-4 lg:py-3">
            <Link href={`/${lang}/mensajes/${conversationId}`} className={buttonClass({ variant: "quiet" })}>
              {tf.cancel}
            </Link>
            <Button type="submit" busy={pending} disabled={pending} className="flex-1">
              {pending ? tf.sending : tf.submit}
              <span className="t-data font-normal opacity-80 lg:hidden">· {f.usd(total)}</span>
            </Button>
          </div>
        </aside>
      </div>
    </form>
  );
}

function addDays(iso: string, days: number) {
  const d = new Date(`${iso}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}
