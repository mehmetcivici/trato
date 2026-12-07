import Link from "next/link";
import { ChevronLeft, ExternalLink } from "lucide-react";
import { data, getContext, type MyContext, type ProductEditable, type ProductStatus } from "@/data";
import { setProductStatusAction, deleteProductAction } from "@/actions/supplier";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import { fill, l10n } from "@/i18n/l10n";
import { unitShort } from "@/i18n/labels";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, ErrorState, Loading, Skeleton } from "@/components/ui/states";
import { LandedCostBreakdown } from "@/components/trade/landed-cost";
import { LandedTag } from "@/components/trade/price-tag";
import { portOf } from "@/lib/ports";
import { Notice, OnlySuppliers, SellerTabs, StatusChip } from "./bits";
import { ConfirmSubmit } from "./confirm-submit";
import { ProductForm } from "./product-form";
import { formatInput, type ProductDraft } from "./product-rules";

const LANDED_PORT = "VELAG";

export const isSupplierCtx = (ctx: MyContext) => ctx.profile?.role === "supplier" && ctx.company?.kind === "supplier";

/** Kayıtlı ürün → form taslağı (sayılar dilin ondalık ayırıcısıyla). */
function draftFrom(p: ProductEditable | null, lang: Lang, defaultPort: string): ProductDraft & { id: string | null; status: ProductStatus } {
  const s = (o: Partial<Record<"tr" | "es" | "en", string>> | undefined) => ({ tr: o?.tr ?? "", es: o?.es ?? "", en: o?.en ?? "" });
  if (!p) {
    return {
      id: null,
      status: "draft",
      title: s(undefined),
      description: s(undefined),
      category: "",
      hs_code: "",
      unit: "pcs",
      moq: "",
      fob_port: defaultPort,
      lead_time: "",
      sample: false,
      upc: "",
      carton_cbm: "",
      carton_kg: "",
      tiers: [],
      specs: [],
      images: [],
    };
  }
  const x = p.product;
  return {
    id: x.id,
    status: x.status,
    title: s(x.title),
    description: s(x.description),
    category: x.category_id,
    hs_code: x.hs_code ?? "",
    unit: x.unit,
    moq: formatInput(x.moq, lang),
    fob_port: x.fob_port,
    lead_time: String(x.lead_time_days),
    sample: x.sample_available,
    upc: formatInput(x.units_per_carton, lang),
    carton_cbm: formatInput(x.carton_cbm, lang),
    carton_kg: formatInput(x.carton_kg, lang),
    tiers: p.tiers.map((tier) => ({ qty: formatInput(tier.min_qty, lang), price: formatInput(tier.unit_price_usd, lang) })),
    specs: x.specs.map((sp) => ({ k: s(sp.k), v: sp.v })),
    images: p.images.map((i) => i.path),
  };
}

/**
 * Ürün oluştur/düzenle sayfasının gövdesi (Suspense içinde çağrılır). `id` null → yeni ürün.
 * Başkasının ürünü / yok → "bulunamadı" (RLS + company_id süzgeci; adres tahmini işe yaramaz).
 */
export async function ProductEditorView({
  lang,
  t,
  id,
  saved,
  changed,
  actionError,
}: {
  lang: Lang;
  t: Dict;
  id: string | null;
  saved?: string | null;
  /** Durum düğmesinden dönüş (?estado=) */
  changed?: string | null;
  actionError?: string | null;
}) {
  const ctx = await getContext();
  if (!isSupplierCtx(ctx)) return <OnlySuppliers lang={lang} t={t.seller} />;
  const db = data();
  const [cats, ports, product] = await Promise.all([db.listCategories(), db.listPorts(), id ? db.getMyProduct(id) : Promise.resolve(null)]);
  const f = t.sellerForm;
  const tabs = <SellerTabs lang={lang} t={t.seller} active="products" slug={ctx.company!.slug} />;
  if (id && !product) {
    return (
      <>
        {tabs}
        <EmptyState
          title={f.notFound}
          text={f.notFoundText}
          action={
            <Link href={`/${lang}/proveedor/productos`} className={buttonClass({ variant: "secondary", size: "sm" })}>
              {t.seller.tabs.products}
            </Link>
          }
        />
      </>
    );
  }
  const origin = ports.filter((p) => p.role === "origin");
  const defaultPort = ctx.company?.main_port && origin.some((p) => p.code === ctx.company!.main_port) ? ctx.company.main_port : (origin[0]?.code ?? "TRMER");
  const categories = cats
    .filter((c) => !c.parent_id)
    .flatMap((c) => [c, ...cats.filter((x) => x.parent_id === c.id)])
    .map((c) => ({ id: c.id, name: `${c.parent_id ? "— " : ""}${l10n(c.name, lang)}`, hs_chapter: c.hs_chapter }));
  const initial = draftFrom(product, lang, defaultPort);
  const p = product?.product ?? null;
  const nf = fmt(lang);
  const isStatus = (v: string | null | undefined): v is ProductStatus => v === "draft" || v === "active" || v === "paused";
  const savedMsg = isStatus(saved) ? f.saved[saved] : isStatus(changed) ? t.seller.list.changed[changed] : null;

  return (
    <>
      {tabs}
      <div className="mb-4 flex flex-wrap items-center gap-x-3 gap-y-2">
        <Link href={`/${lang}/proveedor/productos`} className="inline-flex items-center gap-1 text-sm text-ink-2 hover:text-ink">
          <ChevronLeft aria-hidden className="size-4" />
          {t.seller.tabs.products}
        </Link>
        <h1 className="t-head w-full text-[22px] leading-7 lg:text-[24px]">{p ? l10n(p.title, lang) || f.editTitle : f.newTitle}</h1>
        {p && (
          <div className="t-data flex w-full flex-wrap items-center gap-x-3 gap-y-2 text-sm text-ink-2">
            <StatusChip status={p.status} t={t.seller.status} />
            <span>{fill(f.updatedAt, { date: nf.date(p.updated_at) })}</span>
            {p.status === "active" && (
              <Link href={`/${lang}/producto/${p.slug}`} className="inline-flex items-center gap-1 font-semibold text-sea hover:underline">
                {f.actions.view}
                <ExternalLink aria-hidden className="size-3.5" />
              </Link>
            )}
            <span className="ml-auto flex gap-2">
              {p.status === "active" && (
                <StatusButton lang={lang} id={p.id} status="paused" label={f.actions.pause} back={`/${lang}/proveedor/productos/${p.id}`} />
              )}
              <form action={deleteProductAction}>
                <input type="hidden" name="lang" value={lang} />
                <input type="hidden" name="id" value={p.id} />
                <input type="hidden" name="back" value={`/${lang}/proveedor/productos/${p.id}`} />
                <ConfirmSubmit label={f.actions.delete} confirm={f.actions.deleteConfirm} />
              </form>
            </span>
          </div>
        )}
      </div>
      <ProductForm
        key={p?.updated_at ?? "new"}
        lang={lang}
        t={{ sellerForm: t.sellerForm, seller: t.seller, units: t.units, errors: t.errors, common: t.common, landed: t.landed }}
        companyId={ctx.company!.id}
        categories={categories}
        ports={origin.map((x) => ({ code: x.code, name: x.name }))}
        initial={initial}
        notice={
          <>
            {savedMsg && <Notice>{savedMsg}</Notice>}
            {actionError && <ErrorState title={errorText(t.errors, actionError)} />}
          </>
        }
        aside={p ? <LandedPreview lang={lang} t={t} product={product!} /> : undefined}
      />
    </>
  );
}

function StatusButton({ lang, id, status, label, back }: { lang: Lang; id: string; status: ProductStatus; label: string; back: string }) {
  return (
    <form action={setProductStatusAction}>
      <input type="hidden" name="lang" value={lang} />
      <input type="hidden" name="id" value={id} />
      <input type="hidden" name="status" value={status} />
      <input type="hidden" name="back" value={back} />
      <button type="submit" className={buttonClass({ variant: "quiet", size: "sm" })} data-status-action={status}>
        {label}
      </button>
    </form>
  );
}

/** Kayıtlı ürünün La Guaira'ya MOQ indirilmiş maliyeti (estimate_landed_cost; formül kopyalanmaz). */
async function LandedPreview({ lang, t, product }: { lang: Lang; t: Dict; product: ProductEditable }) {
  const f = t.sellerForm;
  const p = product.product;
  if (!product.tiers.length) return <p className="rounded-box border border-line bg-paper p-4 text-sm text-ink-2">{f.landed.noTiers}</p>;
  const [ports, res] = await Promise.all([
    data().listPorts(),
    data()
      .estimateLandedCost(p.id, p.moq, LANDED_PORT)
      .then((v) => ({ ok: true as const, v }))
      .catch((e: { code?: string }) => ({ ok: false as const, code: e?.code ?? "unavailable" })),
  ]);
  const port = portOf(ports, LANDED_PORT);
  if (!res.ok) return <ErrorState title={errorText(t.errors, res.code)} />;
  const lc = res.v;
  const nf = fmt(lang);
  const us = unitShort(t.units, p.unit);
  return (
    <section aria-labelledby="landed-prev" className="rounded-box border border-line bg-paper p-4" data-testid="landed-preview">
      <h2 id="landed-prev" className="t-head text-[15px]">
        {fill(f.landed.title, { port: port.name })}
      </h2>
      <div className="@container mt-3 flex flex-wrap items-baseline gap-x-3 gap-y-1">
        <LandedTag amount={lc.per_unit_usd} portName={port.name} t={t.price} lang={lang} size="lg" />
        <span className="t-data text-sm text-ink-2">{fill(f.landed.perUnit, { unit: us })}</span>
      </div>
      <p className="t-data mt-2 text-sm text-ink-2">
        FOB {nf.usd(lc.unit_price_usd)} · {fill(t.landed.total, { port: port.name })}: <span className="font-semibold text-ink">{nf.usd(lc.total_usd)}</span>
      </p>
      <details className="mt-3 border-t border-line pt-2">
        <summary className="cursor-pointer text-sm font-semibold text-sea">{f.landed.open}</summary>
        <LandedCostBreakdown
          className="mt-2"
          lc={lc}
          unit={p.unit}
          hsChapter={(p.hs_code ?? "").slice(0, 2)}
          portName={port.name}
          lang={lang}
          t={t.landed}
          units={t.units}
          days_t={t.common.days}
        />
      </details>
    </section>
  );
}

export function EditorSkeleton({ t }: { t: Dict }) {
  return (
    <Loading label={t.common.loading} className="grid gap-5 lg:grid-cols-[minmax(0,1fr)_340px]">
      <div className="space-y-4">
        <Skeleton className="h-8 w-1/2" />
        <Skeleton className="h-56 w-full" />
        <Skeleton className="h-32 w-full" />
        <Skeleton className="h-48 w-full" />
      </div>
      <Skeleton className="h-40 w-full" />
    </Loading>
  );
}
