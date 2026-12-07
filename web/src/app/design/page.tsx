/**
 * /design — bileşen galerisi (yönetici denetimi için). Tüm imza ögeler tüm durumlarıyla.
 * Sabit tarihli sabit veri kullanır; sayfa tamamen statik üretilir.
 */
import type { ReactNode } from "react";
import { notFound } from "next/navigation";
import { brand } from "@/config/brand";
import { getDict } from "@/i18n";
import type { Lang } from "@/i18n/config";
import { fmt } from "@/i18n/format";
import { fill, l10n } from "@/i18n/l10n";
import { unitShort } from "@/i18n/labels";
import type { ProductListRow, QuoteWithItems } from "@/data/types";
import { buildProducts, ports, suppliers } from "@/data/fixtures/catalog";
import { buildActivity } from "@/data/fixtures/activity";
import { estimate } from "@/data/fixtures/landed";
import { Logo } from "@/components/shell/logo";
import { Button, buttonClass } from "@/components/ui/button";
import { Checkbox, Field, Input, InputWithSuffix, Select, Textarea } from "@/components/ui/form";
import { EmptyState, ErrorState, Loading, Skeleton } from "@/components/ui/states";
import { LandedTag, PriceTag } from "@/components/trade/price-tag";
import { VolumeBar } from "@/components/trade/volume-bar";
import { portOf } from "@/lib/ports";
import { RouteStrip } from "@/components/trade/route-strip";
import { ProductCard } from "@/components/trade/product-card";
import { SupplierBadge, SupplierLine, VerificationMark } from "@/components/trade/supplier-badge";
import { LandedCostBreakdown } from "@/components/trade/landed-cost";
import { QuoteCard } from "@/components/trade/quote-card";
import { OrderTimeline } from "@/components/trade/order-timeline";
import { ChatBubble, SystemNotice } from "@/components/trade/chat-bubble";
import { systemText } from "@/components/trade/system-text";
import { RfqHeader, RfqRow } from "@/components/trade/rfq-row";

const lang: Lang = "es";
const t = getDict(lang);
const f = fmt(lang);
const NOW = new Date("2026-12-05T15:00:00Z");
const FX_AT = "2026-12-05T13:00:00Z";
const products = buildProducts(NOW);
const act = buildActivity(NOW);

function row(slug: string, dest = "VELAG"): ProductListRow {
  const p = products.find((x) => x.product.slug === slug)!;
  const s = suppliers.find((x) => x.id === p.product.company_id)!;
  return {
    id: p.product.id,
    slug,
    title: p.product.title,
    image_path: p.images[0]?.path ?? null,
    category_id: p.product.category_id,
    category_slug: "",
    company_region: s.region,
    sample_available: p.product.sample_available,
    freight_included: true,
    transit_days: null,
    rank: null,
    total_count: 1,
    duty_confidence: "medium",
    company_id: s.id,
    company_name: s.name,
    company_slug: s.slug,
    company_verification: s.verification,
    company_avg_response_minutes: s.avg_response_minutes,
    moq: p.product.moq,
    unit: p.product.unit,
    fob_port: p.product.fob_port,
    price_moq_usd: p.tiers[0].unit_price_usd,
    price_best_usd: p.tiers[p.tiers.length - 1].unit_price_usd,
    lead_time_days: p.product.lead_time_days,
    landed_unit_usd: estimate(p.product, p.tiers, p.product.moq, dest, FX_AT).per_unit_usd,
    dest_port: dest,
    created_at: p.product.created_at,
  };
}
const lc = (slug: string, qty: number, dest = "VELAG") => {
  const p = products.find((x) => x.product.slug === slug)!;
  return estimate(p.product, p.tiers, qty, dest, FX_AT);
};

function Section({ id, title, children }: { id: string; title: string; children: ReactNode }) {
  return (
    <section aria-labelledby={id} className="border-t border-line py-8">
      <h2 id={id} className="t-head mb-4 text-lg">
        {title}
      </h2>
      {children}
    </section>
  );
}
function Label({ children }: { children: ReactNode }) {
  return <p className="t-data mb-1.5 text-xs text-ink-3-text">{children}</p>;
}

export default function DesignPage() {
  // Yalnız geliştirme galerisi: üretimde 404 (sabit veri + formül kopyası herkese açılmasın).
  if (process.env.NODE_ENV === "production") notFound();
  const pcs = unitShort(t.units, "pcs");
  const set = unitShort(t.units, "set");
  const qSent = act.quotes[0];
  const qAccepted = act.quotes[1];
  const qCfr = act.quotes[2];
  const declined: QuoteWithItems = { ...qSent, id: `${qSent.id.slice(0, -1)}9`, status: "declined" };
  const withdrawn: QuoteWithItems = { ...qSent, id: `${qSent.id.slice(0, -1)}8`, status: "withdrawn" };
  const order1 = act.orders[0];
  const ev1 = act.events.filter((e) => e.order_id === order1.id);
  const order2 = act.orders[1];
  const ev2 = act.events.filter((e) => e.order_id === order2.id);
  const cancelledEvents = [...ev1.slice(0, 3), { ...ev1[0], id: "x", status: "cancelled" as const, created_at: ev1[2].created_at }];
  const msgs = act.messages.filter((m) => m.conversation_id === act.conversations[0].id);
  const prodMsg = msgs[0];
  const theirs = msgs[1];
  const noTr = msgs[5];
  const sys = act.messages.find((m) => m.system_event === "quote_accepted")!;
  const rfqMsg = act.messages.find((m) => m.kind === "rfq")!;
  const towel = row("toalla-algodon-70x140");

  const colors: [string, string, string][] = [
    ["ink", "#13211C", "bg-ink"],
    ["ink-2", "#4A5852", "bg-ink-2"],
    ["ink-3", "#7C8782", "bg-ink-3"],
    ["paper", "#FFFFFF", "bg-paper"],
    ["ground", "#F2F4F1", "bg-ground"],
    ["line", "#D9DDD7", "bg-line"],
    ["sea", "#0F5C4D", "bg-sea"],
    ["sea-deep", "#0A4238", "bg-sea-deep"],
    ["sea-wash", "#E3EFEA", "bg-sea-wash"],
    ["tag", "#FFD23F", "bg-tag"],
    ["tag-deep", "#7A5B00", "bg-tag-deep"],
    ["signal", "#D9432F", "bg-signal-ink"],
    ["ok", "#1F8A4C", "bg-ok"],
  ];

  return (
    <div className="mx-auto max-w-[1200px] px-4 pb-16 lg:px-6">
      <header className="flex flex-wrap items-end justify-between gap-4 py-6">
        <div>
          <Logo />
          <h1 className="t-head mt-4 text-2xl">{t.design.title}</h1>
          <p className="mt-1 text-sm text-ink-2">{t.design.intro}</p>
        </div>
        <nav aria-label={t.design.title} className="t-data flex flex-wrap gap-x-3 gap-y-1 text-sm">
          {["tokens", "buttons", "forms", "price", "volume", "route", "card", "supplier", "landed", "quote", "timeline", "chat", "rfq", "states"].map((id) => (
            <a key={id} href={`#s-${id}`} className="text-sea hover:underline">
              {id}
            </a>
          ))}
        </nav>
      </header>

      <Section id="s-tokens" title={t.design.tokens}>
        <ul className="grid grid-cols-3 gap-2 sm:grid-cols-5 lg:grid-cols-7">
          {colors.map(([name, hex, cls]) => (
            <li key={name} className="overflow-hidden rounded-box border border-line bg-paper">
              <span className={`block h-12 ${cls}`} />
              <span className="t-data block px-2 py-1 text-xs">
                <b>{name}</b> <span className="text-ink-3-text">{hex}</span>
              </span>
            </li>
          ))}
        </ul>
        <h3 className="t-head mt-6 mb-2 text-sm">{t.design.type}</h3>
        <div className="space-y-2 rounded-box border border-line bg-paper p-4">
          <p className="t-brand text-[32px] leading-9">{brand.wordmark} · Puerto Cabello · İstanbul</p>
          <p className="t-head text-2xl">Toalla de baño 70×140 cm — wdth 108 / 650</p>
          <p className="text-base">Rizo doble de algodón peinado, orillo tejido. Ñandú, ğ ş ı İ — wdth 100 / 400</p>
          <p className="t-narrow text-sm">Responde en ~2 h · Exporta desde 2009 — wdth 88</p>
          <p className="t-data text-sm">1.000 {pcs} · $3,85 · 41,5 / 68 m³ · TRIST → VEPBL · 27 días — wdth 84 + tabular-nums</p>
        </div>
      </Section>

      <Section id="s-buttons" title={t.design.buttons}>
        <div className="flex flex-wrap items-center gap-3">
          <Button>{t.quote.accept}</Button>
          <Button variant="secondary">{t.product.share}</Button>
          <Button variant="quiet">{t.quote.decline}</Button>
          <Button variant="danger">{t.quote.withdraw}</Button>
          <Button busy disabled>
            {t.quote.working}
          </Button>
          <Button disabled>{t.quote.accept}</Button>
          <Button size="sm">{t.quote.accept}</Button>
          <Button size="lg">{t.product.contact}</Button>
          <a href="#s-buttons" className={buttonClass({ variant: "secondary", size: "sm" })}>
            {t.home.rfqsAll}
          </a>
        </div>
      </Section>

      <Section id="s-forms" title={t.design.forms}>
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          <Field id="d1" label={t.rfq.form.fTitle} hint={t.rfq.form.fTitleHint}>
            <Input id="d1" placeholder={t.rfq.form.fTitleHint} />
          </Field>
          <Field id="d2" label={t.rfq.form.fTitle} error={t.rfq.form.errTitle}>
            <Input id="d2" defaultValue="To" invalid />
          </Field>
          <Field id="d3" label={t.landed.qty}>
            <InputWithSuffix id="d3" defaultValue="3.000" suffix={pcs} />
          </Field>
          <Field id="d4" label={t.landed.port}>
            <Select id="d4" defaultValue="VEPBL">
              {ports.filter((p) => p.role === "destination").map((p) => (
                <option key={p.code} value={p.code}>
                  {p.name} · {p.code}
                </option>
              ))}
            </Select>
          </Field>
          <Field id="d5" label={t.rfq.form.fDetails} optional={t.common.optional}>
            <Textarea id="d5" rows={3} placeholder={t.rfq.form.fDetailsHint} />
          </Field>
          <div className="flex flex-col gap-3">
            <Field id="d6" label={t.rfq.form.fNeededBy}>
              <Input id="d6" disabled defaultValue="2027-01-20" type="date" />
            </Field>
            <Checkbox label={t.rfq.verifiedBuyer} defaultChecked />
          </div>
        </div>
      </Section>

      <Section id="s-price" title={t.design.priceTag}>
        <div className="grid gap-6 sm:grid-cols-3">
          <div>
            <Label>sm</Label>
            <PriceTag fob={3.85} unitShort={pcs} landed={5.72} portName="La Guaira" t={t.price} lang={lang} size="sm" />
          </div>
          <div>
            <Label>md · FOB TRIST</Label>
            <PriceTag fob={3.85} unitShort={pcs} landed={5.72} portName="La Guaira" fobPortCode="TRIST" t={t.price} lang={lang} />
          </div>
          <div>
            <Label>lg</Label>
            <PriceTag fob={18.4} unitShort={set} landed={26.11} portName="Puerto Cabello" fobPortCode="TRMER" t={t.price} lang={lang} size="lg" />
          </div>
          <div>
            <Label>{"< $1 · 3 decimales"}</Label>
            <PriceTag fob={0.034} unitShort={pcs} landed={0.052} portName="Maracaibo" t={t.price} lang={lang} />
          </div>
          <div>
            <Label>{t.states.noImage} / sin costo puesto</Label>
            <PriceTag fob={6.8} unitShort={set} landed={null} portName="La Guaira" t={t.price} lang={lang} />
          </div>
          <div className="@container w-[180px]">
            <Label>@container {"<"} 210 px → código</Label>
            <LandedTag amount={5.72} portName="Puerto Cabello" portCode="VEPBL" t={t.price} lang={lang} size="sm" />
          </div>
        </div>
      </Section>

      <Section id="s-volume" title={t.design.volume}>
        <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">
          {[0, 9, 41.5, 90].map((cbm) => (
            <div key={cbm}>
              <Label>{f.cbm(cbm)}</Label>
              <VolumeBar capacity={68} used={cbm} label={fill(t.quoteForm.share, { pct: f.pct(Math.round((cbm / 68) * 1000) / 10), cap: f.cbm(68) })} />
              <p className="t-data mt-1.5 text-xs text-ink-2">
                {cbm > 68 ? fill(t.quoteForm.shareMany, { n: Math.ceil(cbm / 68) }) : fill(t.quoteForm.share, { pct: f.pct(Math.round((cbm / 68) * 1000) / 10), cap: f.cbm(68) })}
              </p>
            </div>
          ))}
        </div>
      </Section>

      <Section id="s-route" title={t.design.route}>
        <div className="space-y-4">
          <RouteStrip origin={portOf(ports, "TRMER")} dest={portOf(ports, "VELAG")} days={24} t={t.route} days_t={t.common.days} lang={lang} />
          <RouteStrip origin={portOf(ports, "TRIST")} dest={portOf(ports, "VEPBL")} days={29} t={t.route} days_t={t.common.days} lang={lang} size="sm" />
          <div className="w-[260px]">
            <Label>260 px → códigos</Label>
            <RouteStrip origin={portOf(ports, "TRIST")} dest={portOf(ports, "VEMAR")} days={33} t={t.route} days_t={t.common.days} lang={lang} size="sm" />
          </div>
        </div>
      </Section>

      <Section id="s-card" title={t.design.productCard}>
        <ul className="grid grid-cols-2 gap-3 md:grid-cols-4">
          {[row("toalla-algodon-70x140"), row("pastillas-freno-delanteras"), row("hervidor-electrico-17l", "VEPBL"), row("porcelanato-60x60", "VEMAR")].map(
            (r) => (
              <li key={r.id} className="flex">
                <ProductCard row={r} href="#s-card" portName={portOf(ports, r.dest_port).name} lang={lang} t={t} className="w-full" />
              </li>
            ),
          )}
        </ul>
        <p className="mt-2 text-xs text-ink-3-text">
          {t.states.noImage}: {l10n(row("pastillas-freno-delanteras").title, lang)} · {t.supplier.verification.pending}: Ege Karo ·{" "}
          {t.supplier.verification.none}: Bursa
        </p>
      </Section>

      <Section id="s-supplier" title={t.design.supplier}>
        <div className="grid gap-4 lg:grid-cols-3">
          {[suppliers[1], suppliers[4], suppliers[6]].map((s) => (
            <div key={s.id} className="rounded-box border border-line bg-paper p-4">
              <SupplierBadge supplier={s} t={t.supplier} lang={lang} portName={portOf(ports, s.main_port ?? "").name} showAbout={false} />
            </div>
          ))}
        </div>
        <div className="mt-4 flex flex-wrap gap-6 rounded-box border border-line bg-paper p-4">
          <SupplierLine name={suppliers[1].name} verification="verified" avgResponseMinutes={40} t={t.supplier} />
          <VerificationMark status="verified" t={t.supplier} />
          <VerificationMark status="pending" t={t.supplier} />
          <VerificationMark status="none" t={t.supplier} />
        </div>
      </Section>

      <Section id="s-landed" title={t.design.landed}>
        <div className="grid gap-6 lg:grid-cols-2">
          <div className="rounded-box border border-line bg-paper p-4">
            <Label>LCL · {l10n(towel.title, lang)} · 1.000 {pcs} → VELAG</Label>
            <LandedCostBreakdown lc={lc("toalla-algodon-70x140", 1000)} unit="pcs" hsChapter="63" portName="La Guaira" lang={lang} t={t.landed} units={t.units} days_t={t.common.days} />
          </div>
          <div className="rounded-box border border-line bg-paper p-4">
            <Label>FCL · espagueti · 2.000 cajas → VEPBL · busy</Label>
            <LandedCostBreakdown lc={lc("espagueti-500g", 2000, "VEPBL")} unit="box" hsChapter="19" portName="Puerto Cabello" lang={lang} t={t.landed} units={t.units} days_t={t.common.days} busy />
          </div>
        </div>
      </Section>

      <Section id="s-quote" title={t.design.quote}>
        <div className="grid gap-4 lg:grid-cols-2">
          <div>
            <Label>{t.design.viewer}: {t.design.buyerView} · sent</Label>
            <QuoteCard
              quote={qSent}
              viewerRole="buyer"
              lang={lang}
              t={t.quote}
              units={t.units}
              days_t={t.common.days}
              actions={
                <div className="flex gap-2">
                  <Button variant="quiet" size="sm">
                    {t.quote.decline}
                  </Button>
                  <Button size="sm">{t.quote.accept}</Button>
                </div>
              }
            />
          </div>
          <div>
            <Label>{t.design.viewer}: {t.design.supplierView} · sent · CFR</Label>
            <QuoteCard
              quote={qCfr}
              viewerRole="supplier"
              lang={lang}
              t={t.quote}
              units={t.units}
              days_t={t.common.days}
              actions={
                <Button variant="danger" size="sm">
                  {t.quote.withdraw}
                </Button>
              }
            />
          </div>
          <div>
            <Label>accepted</Label>
            <QuoteCard quote={qAccepted} viewerRole="buyer" lang={lang} t={t.quote} units={t.units} days_t={t.common.days} orderHref="#s-timeline" />
          </div>
          <div className="space-y-4">
            <div>
              <Label>declined</Label>
              <QuoteCard quote={declined} viewerRole="buyer" lang={lang} t={t.quote} units={t.units} days_t={t.common.days} />
            </div>
            <div>
              <Label>withdrawn</Label>
              <QuoteCard quote={withdrawn} viewerRole="buyer" lang={lang} t={t.quote} units={t.units} days_t={t.common.days} />
            </div>
          </div>
        </div>
      </Section>

      <Section id="s-timeline" title={t.design.timeline}>
        <div className="space-y-6 rounded-box border border-line bg-paper p-4">
          <div>
            <Label>{order1.number} · in_production · horizontal</Label>
            <OrderTimeline number={order1.number} status={order1.status} events={ev1} lang={lang} t={t.order} layout="horizontal" />
          </div>
          <div>
            <Label>{order2.number} · shipped · horizontal</Label>
            <OrderTimeline number={order2.number} status={order2.status} events={ev2} lang={lang} t={t.order} layout="horizontal" />
          </div>
          <div>
            <Label>cancelled · horizontal</Label>
            <OrderTimeline number="TRT-26-000029" status="cancelled" events={cancelledEvents} lang={lang} t={t.order} layout="horizontal" />
          </div>
          <div className="grid gap-6 sm:grid-cols-2">
            <div>
              <Label>vertical (móvil)</Label>
              <OrderTimeline number={order1.number} status={order1.status} events={ev1} lang={lang} t={t.order} layout="vertical" />
            </div>
            <div>
              <Label>cancelled · vertical</Label>
              <OrderTimeline number="TRT-26-000029" status="cancelled" events={cancelledEvents} lang={lang} t={t.order} layout="vertical" />
            </div>
          </div>
        </div>
      </Section>

      <Section id="s-chat" title={t.design.chat}>
        <div className="flex max-w-3xl flex-col gap-3 rounded-box border border-line bg-ground p-4">
          <Label>producto · propio (con traducción)</Label>
          <ChatBubble message={prodMsg} mine viewerLang={lang} timeLabel={f.time(prodMsg.created_at)} product={towel} portName="La Guaira" t={t} />
          <Label>proveedor · traducido</Label>
          <ChatBubble message={theirs} mine={false} viewerLang={lang} timeLabel={f.time(theirs.created_at)} t={t} />
          <Label>proveedor · sin traducción (solo original)</Label>
          <ChatBubble message={noTr} mine={false} viewerLang={lang} timeLabel={f.time(noTr.created_at)} t={t} />
          <Label>solicitud</Label>
          <ChatBubble message={rfqMsg} mine={false} viewerLang={lang} timeLabel={f.time(rfqMsg.created_at)} rfq={act.rfqs[1]} t={t} />
          <Label>enviando / no enviado</Label>
          <ChatBubble message={{ ...theirs, id: "s1", body: "¿Pueden enviar muestra a Valencia?", lang: "es", translations: {} }} mine viewerLang={lang} timeLabel={f.time(NOW)} status="sending" t={t} />
          <ChatBubble message={{ ...theirs, id: "s2", body: "¿Pueden enviar muestra a Valencia?", lang: "es", translations: {} }} mine viewerLang={lang} timeLabel={f.time(NOW)} status="failed" t={t} />
          <Label>sistema</Label>
          <SystemNotice text={systemText(sys, t.chat, t.order.status, "TRT-26-000041")} timeLabel={f.dateShort(sys.created_at)} iso={sys.created_at} />
          <SystemNotice
            text={systemText({ ...sys, system_event: "order_status:shipped" }, t.chat, t.order.status)}
            timeLabel={f.dateShort(sys.created_at)}
            iso={sys.created_at}
          />
        </div>
      </Section>

      <Section id="s-rfq" title={t.design.rfq}>
        <div className="rounded-box border border-line bg-paper">
          <RfqHeader t={t.rfq} className="pt-3" />
          <ul className="divide-y divide-line">
            {act.rfqs.slice(0, 3).map((r) => (
              <li key={r.id}>
                <RfqRow rfq={r} categoryName="Textil para el hogar" now={NOW} lang={lang} t={t.rfq} units={t.units} />
              </li>
            ))}
          </ul>
        </div>
        <ul className="mt-4 max-w-sm divide-y divide-line rounded-box border border-line bg-paper px-3">
          {act.rfqs.slice(3, 6).map((r) => (
            <li key={r.id}>
              <RfqRow rfq={r} now={NOW} lang={lang} t={t.rfq} units={t.units} variant="compact" />
            </li>
          ))}
        </ul>
      </Section>

      <Section id="s-states" title={t.design.states}>
        <div className="grid gap-4 lg:grid-cols-3">
          <EmptyState
            title={t.home.noResultsCat}
            text={t.home.noResultsText}
            action={<button className={buttonClass({ variant: "secondary", size: "sm" })}>{t.home.clear}</button>}
          />
          <ErrorState
            title={t.states.errorTitle}
            text={t.states.errorText}
            action={
              <Button variant="secondary" size="sm">
                {t.states.retry}
              </Button>
            }
          />
          <Loading label={t.common.loading} className="space-y-2 rounded-box border border-line bg-paper p-4">
            <Skeleton className="h-4 w-2/3" />
            <Skeleton className="h-4 w-full" />
            <Skeleton className="h-16 w-full" />
          </Loading>
        </div>
        <p className="t-data mt-4 text-xs text-ink-3-text">
          {unitShort(t.units, "pcs")} · {f.usd(1234.5)} · {f.ves(480_123.45)} · {f.date(NOW)} · {f.cbm(41.5)} · {f.pct(16)}
        </p>
      </Section>
    </div>
  );
}
