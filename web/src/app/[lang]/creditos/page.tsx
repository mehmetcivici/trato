/* eslint-disable @next/next/no-img-element -- küçük lisans tablosu görselleri, Storage'dan doğrudan */
import type { Metadata } from "next";
import Link from "next/link";
import { Suspense } from "react";
import { getDict, getLang, type Dict } from "@/i18n";
import type { Lang } from "@/i18n/config";
import { fill, l10n, plural } from "@/i18n/l10n";
import { publicUrl } from "@/data/storage";
import { listCredits, type CreditRow } from "@/lib/public-data";
import { pageMeta } from "@/lib/seo";
import { brand } from "@/config/brand";
import { Skeleton } from "@/components/ui/states";

export async function generateMetadata(): Promise<Metadata> {
  const lang = await getLang();
  const t = getDict(lang);
  return pageMeta({ lang, path: "/creditos", title: t.seo.credits.title, description: t.seo.credits.description });
}

export default async function CreditsPage() {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <div className="mx-auto max-w-[1100px] px-4 pt-4 lg:px-6 lg:pt-6">
      <h1 className="t-head text-[24px] leading-8 lg:text-[28px]">{t.credits.title}</h1>
      <p className="mt-1 max-w-[68ch] text-[15px] text-ink-2">{fill(t.credits.intro, { brand: brand.name })}</p>
      <p className="mt-2 max-w-[68ch] text-[14px] text-ink-2">{t.credits.changes}</p>
      <Suspense fallback={<Skeleton className="mt-6 h-64 w-full" />}>
        <CreditTables lang={lang} t={t} />
      </Suspense>
    </div>
  );
}

/** "CC BY-SA 4.0" → "CC BY-SA"; "CC0 1.0" → "CC0"; "Public domain", "Pixabay Content License", "Unsplash License" aynen (sürüm numarası yok). */
const family = (lic: string | null) => (lic ? lic.replace(/\s+\d.*$/, "").replace(/^CC0$/, "CC0") : "—");

async function CreditTables({ lang, t }: { lang: Lang; t: Dict }) {
  const rows = await listCredits();
  if (!rows.length) return <p className="mt-6 text-sm text-ink-2">{t.credits.empty}</p>;
  const byFamily = new Map<string, number>();
  for (const r of rows) byFamily.set(family(r.credit.license), (byFamily.get(family(r.credit.license)) ?? 0) + 1);
  const products = rows.filter((r) => r.kind === "product").sort((a, b) => l10n(a.name, lang).localeCompare(l10n(b.name, lang), lang));
  const cats = rows.filter((r) => r.kind === "category");
  return (
    <>
      <p className="t-data mt-4 text-[13px] text-ink-2">
        {plural(lang, rows.length, t.credits.count)}
        {" · "}
        {[...byFamily.entries()].sort((a, b) => b[1] - a[1]).map(([k, n]) => `${k} ${n}`).join(" · ")}
      </p>
      <Group title={t.credits.products} rows={products} lang={lang} t={t} />
      <Group title={t.credits.categories} rows={cats} lang={lang} t={t} />
    </>
  );
}

const GRID =
  "grid grid-cols-[48px_minmax(0,1fr)] gap-x-3 gap-y-0.5 sm:grid-cols-[48px_minmax(0,2.2fr)_minmax(0,1.4fr)_minmax(0,1fr)_minmax(0,1.1fr)_minmax(0,1.3fr)] sm:items-center";

function Group({ title, rows, lang, t }: { title: string; rows: CreditRow[]; lang: Lang; t: Dict }) {
  if (!rows.length) return null;
  const c = t.credits.cols;
  const gid = `g-${title.toLowerCase().replace(/[^a-z0-9]+/gi, "-")}`;
  return (
    // id boşluk içermemeli: aria-labelledby boşlukla ayrılmış id listesidir ("g-Fotos de productos" çözülmüyordu)
    <section className="mt-6" aria-labelledby={gid}>
      <h2 id={gid} className="t-head mb-2 text-[16px]">
        {title} <span className="t-data ml-1 text-[13px] font-normal text-ink-3-text">{rows.length}</span>
      </h2>
      <div className="overflow-hidden rounded-box border border-line bg-paper">
        <div aria-hidden className={`${GRID} t-narrow hidden border-b border-line bg-ground px-3 py-2 text-xs font-semibold text-ink-2 sm:grid`}>
          <span>{c.photo}</span>
          <span>{c.title}</span>
          <span>{c.author}</span>
          <span>{c.license}</span>
          <span>{c.source}</span>
          <span>{c.usedIn}</span>
        </div>
        <ul>
          {rows.map((r) => (
            <li key={`${r.kind}:${r.path}`} className={`${GRID} border-b border-line px-3 py-2 text-[13px] leading-[18px] last:border-b-0`}>
              <img
                src={publicUrl("catalog", r.path, { thumb: true })}
                alt=""
                width={48}
                height={48}
                loading="lazy"
                className="row-span-5 size-12 rounded-tag bg-ground object-cover sm:row-span-1"
              />
              <span className="min-w-0 break-words font-medium">{r.credit.title ?? "—"}</span>
              <span className="col-start-2 min-w-0 break-words text-ink-2 sm:col-start-auto">
                <span className="t-narrow text-ink-3-text sm:hidden">{c.author}: </span>
                {r.credit.author ?? t.credits.unknownAuthor}
              </span>
              <span className="col-start-2 min-w-0 sm:col-start-auto">
                <span className="t-narrow text-ink-3-text sm:hidden">{c.license}: </span>
                {r.credit.license_url ? (
                  <a href={r.credit.license_url} rel="license noopener noreferrer" target="_blank" className="font-medium text-sea underline decoration-sea/40 underline-offset-2 hover:decoration-sea">
                    {r.credit.license ?? "—"}
                  </a>
                ) : (
                  (r.credit.license ?? "—")
                )}
              </span>
              <span className="col-start-2 min-w-0 sm:col-start-auto">
                {r.credit.source_url ? (
                  <a href={r.credit.source_url} rel="noopener noreferrer" target="_blank" className="font-medium text-sea underline decoration-sea/40 underline-offset-2 hover:decoration-sea">
                    {t.credits.viewSource}
                  </a>
                ) : (
                  "—"
                )}
              </span>
              <span className="col-start-2 min-w-0 break-words sm:col-start-auto">
                <Link href={r.kind === "product" ? `/${lang}/producto/${r.slug}` : `/${lang}?categoria=${r.slug}`} className="text-ink-2 underline decoration-line underline-offset-2 hover:text-ink">
                  {l10n(r.name, lang)}
                </Link>
              </span>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
