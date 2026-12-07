import type { Metadata } from "next";
import { Suspense } from "react";
import Link from "next/link";
import { Skeleton } from "@/components/ui/states";
import { notFound } from "next/navigation";
import { getDict, getLang } from "@/i18n";
import { GUIDE_SLUGS, isGuideSlug, loadGuide } from "@/lib/guide";
import { localUrl, pageMeta } from "@/lib/seo";
import { Blocks, Faq, faqGroups } from "@/components/guide/markdown";
import { GuideNav } from "@/components/guide/guide-nav";
import { ToolLinks } from "@/components/guide/try-links";
import { JsonLd } from "@/components/seo/json-ld";
import { plainText, type Block } from "@/lib/markdown";
import { brand } from "@/config/brand";

export function generateStaticParams() {
  return GUIDE_SLUGS.map((slug) => ({ slug }));
}

export async function generateMetadata({ params }: PageProps<"/[lang]/ayuda/[slug]">): Promise<Metadata> {
  const { slug } = await params;
  const lang = await getLang();
  if (!isGuideSlug(slug)) return { title: getDict(lang).guide.notFound };
  const doc = await loadGuide(slug, lang);
  return pageMeta({ lang, path: `/ayuda/${slug}`, title: doc.meta.title, description: doc.meta.description, type: "article" });
}

/** Bir yanıtın düz metni (FAQPage JSON-LD). */
function answerText(blocks: Block[]): string {
  return blocks
    .map((b) => {
      if (b.t === "p") return plainText(b.c);
      if (b.t === "ul" || b.t === "ol") return b.items.map((i) => plainText(i)).join(" ");
      return "";
    })
    .filter(Boolean)
    .join(" ");
}

export default function GuidePage({ params }: PageProps<"/[lang]/ayuda/[slug]">) {
  return (
    <Suspense fallback={<Skeleton className="mx-auto mt-6 h-96 w-full max-w-[1100px]" />}>
      <GuideView params={params} />
    </Suspense>
  );
}

async function GuideView({ params }: { params: PageProps<"/[lang]/ayuda/[slug]">["params"] }) {
  const { slug } = await params;
  if (!isGuideSlug(slug)) notFound();
  const lang = await getLang();
  const t = getDict(lang);
  const doc = await loadGuide(slug, lang);
  const faq = slug === "preguntas";
  const groups = faq ? faqGroups(doc.blocks) : [];
  const ld: Record<string, unknown>[] = [
    {
      "@context": "https://schema.org",
      "@type": "BreadcrumbList",
      itemListElement: [
        { "@type": "ListItem", position: 1, name: brand.name, item: localUrl(lang, "") },
        { "@type": "ListItem", position: 2, name: t.guide.title, item: localUrl(lang, "/ayuda") },
        { "@type": "ListItem", position: 3, name: doc.h1, item: localUrl(lang, `/ayuda/${slug}`) },
      ],
    },
  ];
  if (faq) {
    ld.push({
      "@context": "https://schema.org",
      "@type": "FAQPage",
      mainEntity: groups.map((g) => ({ "@type": "Question", name: g.plainQ, acceptedAnswer: { "@type": "Answer", text: answerText(g.a) } })),
    });
  }
  return (
    <div className="mx-auto max-w-[1100px] px-4 pt-3 lg:px-6 lg:pt-5">
      <JsonLd data={ld} />
      <nav aria-label={t.nav.breadcrumb} className="t-data mb-3 text-xs text-ink-3-text">
        <ol className="flex flex-wrap items-center gap-1.5">
          <li>
            <Link href={`/${lang}/ayuda`} className="-my-[15px] inline-block py-[15px] hover:text-ink hover:underline lg:my-0 lg:py-0">
              {t.guide.breadcrumb}
            </Link>
          </li>
          <li aria-hidden>/</li>
          <li aria-current="page" className="truncate text-ink-2">
            {t.guide.topics[slug]}
          </li>
        </ol>
      </nav>
      <div className="lg:grid lg:grid-cols-[210px_minmax(0,1fr)] lg:gap-10">
        <GuideNav lang={lang} t={t} current={slug} blocks={faq ? [] : doc.blocks} />
        <article className="min-w-0 pb-4">
          <h1 className="t-head max-w-[24em] text-[24px] leading-8 lg:text-[28px] lg:leading-9">{doc.h1}</h1>
          <div className="mt-3">{faq ? <Faq blocks={doc.blocks} lang={lang} /> : <Blocks blocks={doc.blocks} lang={lang} />}</div>
          {slug === "costo-puesto" ? <ToolLinks lang={lang} t={t} /> : null}
        </article>
      </div>
    </div>
  );
}
