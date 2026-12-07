import { Suspense } from "react";
import Link from "next/link";
import { Plus } from "lucide-react";
import { data, getContext } from "@/data";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { l10n } from "@/i18n/l10n";
import { cx } from "@/lib/cx";
import { pageMeta } from "@/lib/seo";
import { buttonClass } from "@/components/ui/button";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { RfqHeader, RfqRow } from "@/components/trade/rfq-row";
import { TranslateTrigger } from "@/components/trade/translate-trigger";
import { RfqQuoteButton } from "@/components/orders/rfq-quote-button";
import { MyRfqs, RfqTabs } from "@/components/orders/my-rfqs";

export async function generateMetadata() {
  const lang = await getLang();
  const t = getDict(lang);
  return pageMeta({ lang, path: "/solicitudes", title: t.seo.rfqs.title, description: t.seo.rfqs.description });
}

export default async function RfqBoardPage({ searchParams }: PageProps<"/[lang]/solicitudes">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1440px] px-4 pt-4 lg:px-6 lg:pt-6">
      <header className="flex flex-wrap items-end justify-between gap-4">
        <div className="max-w-3xl">
          <h1 className="t-head text-[22px] leading-7">{t.rfq.title}</h1>
          <p className="mt-1 text-sm text-ink-2">{t.rfq.intro}</p>
        </div>
        <Suspense fallback={null}>
          <NewRfqButton lang={lang} t={t} />
        </Suspense>
      </header>
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="mt-5 space-y-3">
            {Array.from({ length: 6 }, (_, i) => (
              <Skeleton key={i} className="h-16 w-full" />
            ))}
          </Loading>
        }
      >
        <Board lang={lang} t={t} searchParams={searchParams} />
      </Suspense>
    </div>
  );
}

/** "Publicar solicitud" yalnız alıcıya ve ziyaretçiye (girişe yönlenir); tedarikçi görmez. */
async function NewRfqButton({ lang, t }: { lang: Lang; t: Dict }) {
  const ctx = await getContext();
  if (ctx.profile?.role === "supplier" || ctx.profile?.role === "admin") return null;
  return (
    <Link href={`/${lang}/solicitudes/nueva`} className={buttonClass()}>
      <Plus aria-hidden className="size-4" />
      {t.rfq.new}
    </Link>
  );
}

async function Board({
  lang,
  t,
  searchParams,
}: {
  lang: Lang;
  t: Dict;
  searchParams: PageProps<"/[lang]/solicitudes">["searchParams"];
}) {
  const sp = await searchParams;
  const category = typeof sp.categoria === "string" ? sp.categoria : null;
  const created = typeof sp.nueva === "string" ? sp.nueva : null;
  const db = data();
  const [rfqs, categories, ctx] = await Promise.all([db.listRfqs({ category }), db.listCategories(), getContext()]);
  const role = ctx.company?.kind ?? null;
  // Alıcı: "Mis solicitudes" sekmesi (kendi talepleri, her durum, gelen teklifler) — orders ajanı
  const view = role === "buyer" && sp.vista === "mias" ? "mine" : "all";
  if (view === "mine") {
    return (
      <>
        <RfqTabs lang={lang} active="mine" t={t} />
        <MyRfqs lang={lang} t={t} />
      </>
    );
  }
  const now = new Date();
  const catName = (id: string | null) => {
    const c = categories.find((x) => x.id === id);
    return c ? l10n(c.name, lang) : undefined;
  };
  const chip = (slug: string | null, label: string) => {
    const active = (slug ?? null) === (category ?? null);
    return (
      <li key={slug ?? "all"}>
        <Link
          href={`/${lang}/solicitudes${slug ? `?categoria=${slug}` : ""}`}
          aria-current={active ? "page" : undefined}
          className={cx(
            "flex h-11 items-center rounded-box border px-3 text-sm whitespace-nowrap lg:h-8",
            active ? "border-ink bg-ink text-paper" : "border-line bg-paper hover:border-ink-3",
          )}
        >
          {label}
        </Link>
      </li>
    );
  };
  return (
    <>
      {created && <TranslateTrigger rfqId={created} />}
      {created && (
        <p role="status" className="mt-4 rounded-box border border-ok/40 bg-paper px-4 py-2 text-sm font-semibold text-ok-ink">
          {t.rfq.form.done}
        </p>
      )}
      {role === "buyer" && <RfqTabs lang={lang} active="all" t={t} />}
      <nav aria-label={t.rfq.category} className="-mx-4 mt-4 lg:mx-0">
        {/* Mobilde yatay kayar; masaüstünde sağ kenarda kesik görünmesin diye satır kırılır. */}
        <ul className="relative flex gap-2 overflow-x-auto px-4 pb-1 [scrollbar-width:none] lg:flex-wrap lg:overflow-visible lg:px-0">
          {chip(null, t.home.allCategories)}
          {categories.map((c) => chip(c.slug, l10n(c.name, lang)))}
        </ul>
      </nav>
      {rfqs.length === 0 ? (
        <EmptyState
          className="mt-4"
          title={t.rfq.empty}
          text={t.rfq.emptyHint}
          action={
            <Link href={`/${lang}/solicitudes/nueva`} className={buttonClass({ variant: "secondary", size: "sm" })}>
              {t.rfq.new}
            </Link>
          }
        />
      ) : (
        <div className="mt-4 rounded-box border border-line bg-paper">
          <RfqHeader t={t.rfq} className="pt-3" withAction={role !== null} />
          <ul className="divide-y divide-line">
            {rfqs.map((r) => (
              <li key={r.id}>
                <RfqRow
                  rfq={r}
                  categoryName={catName(r.category_id)}
                  now={now}
                  lang={lang}
                  t={t.rfq}
                  units={t.units}
                  href={`/${lang}/solicitudes/${r.id}`}
                  action={
                    role === "supplier" ? (
                      <RfqQuoteButton rfqId={r.id} quoted={r.quoted_by_me} lang={lang} t={t} />
                    ) : role === "buyer" ? (
                      r.is_mine ? (
                        <Link href={`/${lang}/solicitudes/${r.id}`} className="t-data text-xs font-semibold text-sea hover:underline">
                          {t.rfqReply.mine} · {t.rfqReply.view}
                        </Link>
                      ) : (
                        <span />
                      )
                    ) : undefined
                  }
                />
              </li>
            ))}
          </ul>
        </div>
      )}
    </>
  );
}
