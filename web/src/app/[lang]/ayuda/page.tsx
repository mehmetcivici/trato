import type { Metadata } from "next";
import Link from "next/link";
import { getDict, getLang } from "@/i18n";
import { plural } from "@/i18n/l10n";
import { loadAllGuides } from "@/lib/guide";
import { pageMeta } from "@/lib/seo";
import { faqGroups } from "@/components/guide/markdown";
import { ToolLinks } from "@/components/guide/try-links";

export async function generateMetadata(): Promise<Metadata> {
  const lang = await getLang();
  const t = getDict(lang);
  return pageMeta({ lang, path: "/ayuda", title: t.seo.guide.title, description: t.seo.guide.description });
}

/** Rehber dizini: yoğun satır listesi (konu, ne yanıtlar, içerik sayısı). Derleme anında statik. */
export default async function GuideIndexPage() {
  const lang = await getLang();
  const t = getDict(lang);
  const guides = await loadAllGuides(lang);
  return (
    <div className="mx-auto max-w-[1100px] px-4 pt-4 lg:px-6 lg:pt-6">
      <h1 className="t-head text-[24px] leading-8 lg:text-[28px]">{t.guide.title}</h1>
      <p className="mt-1 max-w-[68ch] text-[15px] text-ink-2">{t.guide.intro}</p>

      <ul className="mt-5 overflow-hidden rounded-box border border-line bg-paper">
        {guides.map(({ slug, doc }) => {
          const n = doc.blocks.filter((b) => b.t === "h2").length;
          const count = slug === "preguntas" ? plural(lang, faqGroups(doc.blocks).length, t.guide.questions) : plural(lang, n, t.guide.sections);
          return (
            <li key={slug} className="border-b border-line last:border-b-0">
              <Link
                href={`/${lang}/ayuda/${slug}`}
                className="grid gap-x-6 gap-y-0.5 px-3 py-3 hover:bg-ground sm:grid-cols-[220px_minmax(0,1fr)_96px] sm:items-baseline"
              >
                <span className="t-head text-[16px] leading-6">{t.guide.topics[slug]}</span>
                <span className="text-[14px] leading-5 text-ink-2">{doc.meta.description}</span>
                <span className="t-data text-xs text-ink-3-text sm:text-right">{count}</span>
              </Link>
            </li>
          );
        })}
      </ul>

      <ToolLinks lang={lang} t={t} />
    </div>
  );
}
