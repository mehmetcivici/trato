import { Suspense } from "react";
import type { Metadata } from "next";
import Link from "next/link";
import { headers } from "next/headers";
import { MessageSquare, PackageOpen } from "lucide-react";
import { data, getContext } from "@/data";
import { errorText } from "@/i18n/errors";
import { asLang, type Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { fmt } from "@/i18n/format";
import { fill, l10n, plural } from "@/i18n/l10n";
import { qtyShort, qtyWithUnit, unitShort } from "@/i18n/labels";
import { getDestPort, getSaveData } from "@/lib/request";
import { contactSupplierAction } from "@/actions/market";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, ErrorState, Loading, Skeleton } from "@/components/ui/states";
import { Gallery } from "@/components/trade/gallery";
import { LandedCalculator } from "@/components/trade/landed-calculator";
import { PriceTag } from "@/components/trade/price-tag";
import { RouteStrip } from "@/components/trade/route-strip";
import { SupplierBadge } from "@/components/trade/supplier-badge";
import { ProductCard } from "@/components/trade/product-card";
import { portOf } from "@/lib/ports";
import { JsonLd } from "@/components/seo/json-ld";
import { publicUrl } from "@/data/storage";
import { localUrl, pageMeta } from "@/lib/seo";

export async function generateMetadata({ params }: PageProps<"/[lang]/producto/[slug]">): Promise<Metadata> {
  const { lang: l, slug } = await params;
  const lang = asLang(l);
  const t = getDict(lang);
  const d = await data().getProduct(slug);
  if (!d) return { title: t.product.notFound, robots: { index: false } };
  const { product: p, tiers, images } = d;
  const f = fmt(lang);
  const ports = await data().listPorts();
  const dest = ports.find((x) => x.code === "VELAG")?.name ?? "La Guaira";
  const vars = {
    title: l10n(p.title, lang),
    price: f.usd(tiers[0]?.unit_price_usd ?? 0),
    unit: unitShort(t.units, p.unit),
    moq: qtyShort(lang, t.units, p.unit, p.moq),
    days: plural(lang, p.lead_time_days, t.common.days),
    port: dest,
    landed: d.landed ? f.usd(d.landed.per_unit_usd) : "",
  };
  return pageMeta({
    lang,
    path: `/producto/${p.slug}`,
    title: vars.title,
    description: fill(d.landed ? t.seo.product : t.seo.productNoLanded, vars),
    image: images[0] ? publicUrl("catalog", images[0].path) : null,
  });
}

export default async function ProductPage({ params, searchParams }: PageProps<"/[lang]/producto/[slug]">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-3 lg:px-6 lg:pt-5">
      <Suspense fallback={<ProductSkeleton t={t} />}>
        <ProductView lang={lang} t={t} params={params} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

async function ProductView({
  lang,
  t,
  params,
  searchParams,
}: {
  lang: Lang;
  t: Dict;
  params: PageProps<"/[lang]/producto/[slug]">["params"];
  searchParams: PageProps<"/[lang]/producto/[slug]">["searchParams"];
}) {
  const [{ slug }, sp] = await Promise.all([params, searchParams]);
  const actionError = typeof sp.error === "string" ? sp.error : null;
  const db = data();
  const [dest, saveData, ports, h, ctx] = await Promise.all([getDestPort(), getSaveData(), db.listPorts(), headers(), getContext()]);
  const d = await db.getProduct(slug, dest);
  if (!d) {
    return (
      <EmptyState
        className="mt-6 max-w-2xl"
        titleAs="h1"
        title={t.product.notFound}
        text={t.product.notFoundText}
        action={
          <Link href={`/${lang}`} className={buttonClass({ variant: "secondary", size: "sm" })}>
            {t.product.backToMarket}
          </Link>
        }
      />
    );
  }
  const { product: p, tiers, supplier, category, images } = d;
  const isSupplier = ctx.profile?.role === "supplier";
  const moqCost = d.landed;
  if (!moqCost || tiers.length === 0) {
    return <EmptyState className="mt-6" titleAs="h1" title={l10n(p.title, lang)} text={errorText(t.errors, "no_price")} />;
  }
  const f = fmt(lang);
  const title = l10n(p.title, lang);
  const destPort = portOf(ports, dest);
  const originPort = portOf(ports, p.fob_port);
  const destPorts = ports.filter((x) => x.role === "destination");
  const us = unitShort(t.units, p.unit);
  const hsChapter = (p.hs_code ?? category.hs_chapter ?? "").slice(0, 2);

  const host = h.get("x-forwarded-host") ?? h.get("host") ?? "";
  const proto = h.get("x-forwarded-proto") ?? (host.startsWith("localhost") ? "http" : "https");
  const shareText = fill(t.product.shareText, {
    title,
    price: f.usd(tiers[0].unit_price_usd),
    unit: us,
    landed: f.usd(moqCost.per_unit_usd),
    port: destPort.name,
    moq: qtyShort(lang, t.units, p.unit, p.moq),
    url: `${proto}://${host}/${lang}/producto/${p.slug}`,
  });

  const facts: [string, string][] = [
    [t.product.moq, qtyWithUnit(lang, t.units, p.unit, p.moq)],
    [t.product.lead, plural(lang, p.lead_time_days, t.common.days)],
    [t.product.origin, `${originPort.name} · ${originPort.code}`],
    [t.product.hs, p.hs_code ?? "—"],
    [t.product.sample, p.sample_available ? t.product.sampleYes : t.product.sampleNo],
  ];
  const packing: [string, string][] = [];
  if (p.units_per_carton) packing.push([t.product.unitsPerCarton, qtyShort(lang, t.units, p.unit, p.units_per_carton)]);
  if (p.carton_cbm) packing.push([t.product.cartonCbm, f.cbm3(p.carton_cbm)]);
  if (p.carton_kg) packing.push([t.product.cartonKg, `${f.dec1(p.carton_kg)} kg`]);
  if (p.carton_cbm) packing.push([t.product.perContainer, f.int(Math.floor(68 / p.carton_cbm))]);

  const productLd = {
    "@context": "https://schema.org",
    "@type": "Product",
    name: title,
    description: l10n(p.description, lang),
    sku: p.slug,
    category: l10n(category.name, lang),
    image: images.map((i) => publicUrl("catalog", i.path)),
    countryOfOrigin: { "@type": "Country", name: "TR" },
    manufacturer: { "@type": "Organization", name: supplier.name },
    offers: {
      "@type": "Offer",
      name: `FOB ${originPort.code}`,
      url: localUrl(lang, `/producto/${p.slug}`),
      priceCurrency: "USD",
      price: tiers[0].unit_price_usd,
      availability: "https://schema.org/InStock",
      itemCondition: "https://schema.org/NewCondition",
      eligibleQuantity: { "@type": "QuantitativeValue", value: p.moq, unitText: us },
      seller: { "@type": "Organization", name: supplier.name, url: localUrl(lang, `/proveedores/${supplier.slug}`) },
    },
  };

  return (
    <>
      <JsonLd data={productLd} />
      <nav aria-label={t.nav.breadcrumb} className="t-data mb-3 text-xs text-ink-3-text">
        <ol className="flex flex-wrap items-center gap-1.5">
          <li>
            <Link href={`/${lang}`} className="-my-[15px] inline-block py-[15px] hover:text-ink hover:underline lg:my-0 lg:py-0">
              {t.nav.market}
            </Link>
          </li>
          <li aria-hidden>/</li>
          <li>
            <Link href={`/${lang}?categoria=${category.slug}`} className="-my-[15px] inline-block py-[15px] hover:text-ink hover:underline lg:my-0 lg:py-0">
              {l10n(category.name, lang)}
            </Link>
          </li>
          <li aria-hidden>/</li>
          <li aria-current="page" className="truncate text-ink-2">
            {title}
          </li>
        </ol>
      </nav>

      <div className="grid grid-cols-[minmax(0,1fr)] gap-x-10 gap-y-6 [grid-template-areas:'gal'_'sum'_'calc'_'side'_'desc'] lg:grid-cols-[minmax(0,5fr)_minmax(0,7fr)] lg:grid-rows-[auto_auto_1fr] lg:[grid-template-areas:'gal_sum'_'desc_calc'_'side_calc']">
        <div className="[grid-area:gal]">
          <Gallery
            images={images}
            title={title}
            saveData={saveData}
            labels={{ photos: t.product.photos, photo: t.product.photo, noImage: t.states.noImage, credit: t.product.photoCredit }}
          />
        </div>

        {/* Özet: başlık, fiyat, temel bilgiler, rota, eylemler, kademeler */}
        <section aria-labelledby="p-title" className="min-w-0 [grid-area:sum]">
          <h1 id="p-title" className="t-head text-[22px] leading-7 lg:text-[26px] lg:leading-8">
            {title}
          </h1>
          <p className="mt-1 text-sm text-ink-2">
            <Link href={`/${lang}/proveedores/${supplier.slug}`} className="hover:underline">
              {supplier.name}
            </Link>
            <span className="text-ink-3-text"> · {supplier.city}</span>
          </p>

          <div className="mt-4 flex flex-wrap items-end gap-x-4 gap-y-2 border-t border-line pt-4">
            <PriceTag
              fob={tiers[0].unit_price_usd}
              unitShort={us}
              landed={moqCost.per_unit_usd}
              portName={destPort.name}
              fobPortCode={p.fob_port}
              t={t.price}
              lang={lang}
              size="lg"
            />
            {moqCost.per_unit_ves != null && (
            <p className="t-data pb-1.5 text-sm text-ink-2">
              {f.ves(moqCost.per_unit_ves)} <span className="text-ink-3-text">/ {us}</span>
            </p>
            )}
          </div>

          <dl className="t-data mt-4 grid grid-cols-2 gap-x-4 gap-y-3 border-y border-line py-3 text-sm sm:grid-cols-5">
            {facts.map(([k, v]) => (
              <div key={k} className="min-w-0">
                <dt className="text-xs text-ink-3-text">{k}</dt>
                <dd className="truncate font-semibold">{v}</dd>
              </div>
            ))}
          </dl>

          <RouteStrip
            className="mt-4"
            origin={originPort}
            dest={destPort}
            days={moqCost.transit_days}
            t={t.route}
            days_t={t.common.days}
            lang={lang}
          />

          {actionError && <ErrorState className="mt-5" title={errorText(t.errors, actionError)} />}
          <div className="mt-5 flex flex-wrap gap-2">
            {!isSupplier && (
            <form action={contactSupplierAction} className="flex-1 sm:flex-none">
              <input type="hidden" name="lang" value={lang} />
              <input type="hidden" name="back" value={`/${lang}/producto/${p.slug}`} />
              <input type="hidden" name="supplier" value={supplier.id} />
              <input type="hidden" name="product" value={p.id} />
              <button type="submit" className={buttonClass({ size: "lg", full: true })}>
                <MessageSquare aria-hidden className="size-4" />
                {t.product.contact}
              </button>
            </form>
            )}
            {!isSupplier && p.sample_available && (
            <form action={contactSupplierAction} className="max-sm:w-full">
              <input type="hidden" name="lang" value={lang} />
              <input type="hidden" name="back" value={`/${lang}/producto/${p.slug}`} />
              <input type="hidden" name="supplier" value={supplier.id} />
              <input type="hidden" name="product" value={p.id} />
              <input type="hidden" name="intent" value="sample" />
              <button type="submit" className={buttonClass({ variant: "secondary", size: "lg", full: true })} data-sample-request>
                <PackageOpen aria-hidden className="size-4" />
                {t.product.sampleRequest}
              </button>
            </form>
            )}
            <a
              href={`https://wa.me/?text=${encodeURIComponent(shareText)}`}
              target="_blank"
              rel="noopener noreferrer"
              className={`${buttonClass({ variant: "secondary", size: "lg" })} max-sm:w-full`}
            >
              {t.product.share}
            </a>
          </div>

          <h2 className="t-head mt-6 text-[15px]">{t.product.tiers}</h2>
          <table className="t-data mt-2 w-full text-sm">
            <thead>
              <tr className="border-b border-line text-xs text-ink-3-text">
                <th scope="col" className="pb-1.5 text-left font-normal">{t.product.tierQty}</th>
                <th scope="col" className="pb-1.5 text-right font-normal">{fill(t.price.fobAt, { port: p.fob_port })}</th>
                <th scope="col" className="pb-1.5 text-right font-normal">{fill(t.product.tierLanded, { port: destPort.code })}</th>
              </tr>
            </thead>
            <tbody>
              {tiers.map((tier) => (
                <tr key={tier.min_qty} className="border-b border-line">
                  <td className="py-2">{fill(t.price.from, { qty: qtyShort(lang, t.units, p.unit, tier.min_qty) })}</td>
                  <td className="py-2 text-right font-semibold">{f.usd(tier.unit_price_usd)}</td>
                  <td className="py-2 text-right">{tier.landed_unit_usd != null ? `≈ ${f.usd(tier.landed_unit_usd)}` : "—"}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </section>

        <section aria-labelledby="p-desc" className="min-w-0 [grid-area:desc]">
          <h2 id="p-desc" className="t-head text-[15px]">{t.product.description}</h2>
          <p className="mt-2 max-w-prose text-[15px] text-ink-2">{l10n(p.description, lang)}</p>
          {p.specs.length > 0 && (
            <>
              <h2 className="t-head mt-5 text-[15px]">{t.product.specs}</h2>
              <dl className="t-data mt-2 grid grid-cols-[minmax(0,2fr)_minmax(0,3fr)] text-sm">
                {p.specs.map((s) => (
                  <div key={s.k.es} className="contents">
                    <dt className="border-b border-line py-1.5 text-ink-3-text">{l10n(s.k, lang)}</dt>
                    <dd className="border-b border-line py-1.5">{s.v}</dd>
                  </div>
                ))}
              </dl>
            </>
          )}
        </section>

        <section aria-labelledby="p-calc" className="min-w-0 self-start rounded-box border border-line bg-paper p-4 [grid-area:calc] sm:p-5">
          <div className="mb-3 flex items-baseline justify-between gap-3">
            <h2 id="p-calc" className="t-head text-[17px]">
              {t.landed.calculator}
            </h2>
            <span className="t-narrow rounded-tag bg-ground px-1.5 py-0.5 text-xs text-ink-2">{t.common.estimated}</span>
          </div>
          <LandedCalculator
            productId={p.id}
            moq={p.moq}
            unit={p.unit}
            hsChapter={hsChapter}
            ports={destPorts}
            initial={moqCost}
            lang={lang}
            t={{ landed: t.landed, units: t.units, common: t.common }}
          />
        </section>

        <div className="flex min-w-0 flex-col gap-4 [grid-area:side]">
          <section aria-label={t.product.supplierBox} className="rounded-box border border-line bg-paper p-4">
            <h2 className="t-narrow mb-2 text-xs text-ink-3-text">{t.product.supplierBox}</h2>
            <SupplierBadge supplier={supplier} t={t.supplier} lang={lang} portName={portOf(ports, supplier.main_port ?? "").name} href={`/${lang}/proveedores/${supplier.slug}`} />
          </section>
          {packing.length > 0 && (
            <section aria-labelledby="p-pack" className="rounded-box border border-line bg-paper p-4">
              <h2 id="p-pack" className="t-head text-[15px]">{t.product.packing}</h2>
              <dl className="t-data mt-2 grid grid-cols-[auto_1fr] gap-x-4 gap-y-1.5 text-sm">
                {packing.map(([k, v]) => (
                  <div key={k} className="contents">
                    <dt className="text-ink-3-text">{k}</dt>
                    <dd className="text-right font-semibold">{v}</dd>
                  </div>
                ))}
              </dl>
              <p className="mt-2 text-xs text-ink-3-text">{t.product.perContainerNote}</p>
            </section>
          )}
        </div>
      </div>

      {d.more_from_supplier.length > 0 && (
        <section aria-labelledby="p-more" className="mt-8 border-t border-line pt-5">
          <h2 id="p-more" className="t-head text-[15px]">
            {t.product.moreFrom}
          </h2>
          <ul className="relative -mx-4 mt-3 flex snap-x gap-3 overflow-x-auto px-4 pb-1 [scrollbar-width:none] lg:mx-0 lg:grid lg:grid-cols-4 lg:px-0 xl:grid-cols-6">
            {d.more_from_supplier.map((r) => (
              <li key={r.id} className="flex w-[46%] shrink-0 snap-start sm:w-[30%] lg:w-auto">
                <ProductCard row={r} href={`/${lang}/producto/${r.slug}`} portName={destPort.name} lang={lang} t={t} saveData={saveData} className="w-full" />
              </li>
            ))}
          </ul>
        </section>
      )}
    </>
  );
}

function ProductSkeleton({ t }: { t: Dict }) {
  return (
    <Loading label={t.common.loading} className="grid gap-8 lg:grid-cols-[5fr_7fr]">
      <Skeleton className="aspect-[4/3] w-full" />
      <div className="space-y-3">
        <Skeleton className="h-8 w-3/4" />
        <Skeleton className="h-4 w-1/3" />
        <Skeleton className="mt-6 h-10 w-1/2" />
        <Skeleton className="h-16 w-full" />
        <Skeleton className="h-40 w-full" />
      </div>
    </Loading>
  );
}
