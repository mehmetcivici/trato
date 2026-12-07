import Link from "next/link";
import { ChevronDown } from "lucide-react";
import type { ReactNode } from "react";
import type { Block, Inline } from "@/lib/markdown";
import { isGuideSlug } from "@/lib/guide-slugs";
import type { Lang } from "@/i18n/config";
import { cx } from "@/lib/cx";

/** Metin içi bağlantı: "/costo-puesto" → "/<lang>/ayuda/costo-puesto"; diğer "/yol" → "/<lang>/yol". */
export function guideHref(lang: Lang, href: string): string {
  if (/^(https?:|mailto:)/.test(href)) return href;
  const slug = href.replace(/^\//, "").split(/[#?]/)[0];
  if (isGuideSlug(slug)) return `/${lang}/ayuda/${slug}${href.includes("#") ? href.slice(href.indexOf("#")) : ""}`;
  return `/${lang}${href.startsWith("/") ? href : `/${href}`}`;
}

function Inlines({ nodes, lang }: { nodes: Inline[]; lang: Lang }): ReactNode {
  return nodes.map((n, i) => {
    if (n.t === "text") return n.v;
    if (n.t === "strong") return <strong key={i} className="font-semibold">{<Inlines nodes={n.c} lang={lang} />}</strong>;
    const href = guideHref(lang, n.href);
    const external = /^https?:/.test(href);
    return (
      <Link
        key={i}
        href={href}
        {...(external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
        className="font-medium text-sea underline decoration-sea/40 underline-offset-2 hover:decoration-sea"
      >
        <Inlines nodes={n.c} lang={lang} />
      </Link>
    );
  });
}

const PROSE = "max-w-[68ch]";

function BlockView({ b, lang }: { b: Block; lang: Lang }) {
  switch (b.t) {
    case "h2":
      return (
        <h2 id={b.id} className={cx(PROSE, "t-head mt-9 scroll-mt-32 border-t border-line pt-4 text-[20px] leading-7 first:mt-0 first:border-t-0 first:pt-0")}>
          <Inlines nodes={b.c} lang={lang} />
        </h2>
      );
    case "h3":
      return (
        <h3 id={b.id} className={cx(PROSE, "t-head mt-6 scroll-mt-32 text-[16px] leading-6")}>
          <Inlines nodes={b.c} lang={lang} />
        </h3>
      );
    case "p":
      return (
        <p className={cx(PROSE, "mt-3 text-[16px] leading-[1.65]")}>
          <Inlines nodes={b.c} lang={lang} />
        </p>
      );
    case "ul":
    case "ol": {
      const Tag = b.t;
      return (
        <Tag className={cx(PROSE, "mt-3 space-y-1.5 pl-5 text-[16px] leading-[1.6] marker:text-ink-3-text", b.t === "ul" ? "list-disc" : "list-decimal marker:tabular-nums")}>
          {b.items.map((it, i) => (
            <li key={i} className="pl-1">
              <Inlines nodes={it} lang={lang} />
            </li>
          ))}
        </Tag>
      );
    }
    case "table": {
      const al = (i: number) => (b.align[i] === "r" ? "text-right" : b.align[i] === "c" ? "text-center" : "text-left");
      return (
        <div className="mt-4 max-w-full overflow-x-auto rounded-box border border-line bg-paper" tabIndex={0}>
          <table className="t-data w-full min-w-[420px] text-[13px] leading-[18px]">
            <thead>
              <tr className="bg-ground text-ink-2">
                {b.head.map((h, i) => (
                  <th key={i} scope="col" className={cx("border-b border-line px-3 py-2 font-semibold", al(i))}>
                    <Inlines nodes={h} lang={lang} />
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {b.rows.map((row, r) => {
                const emphasis = row[0]?.length === 1 && row[0][0].t === "strong";
                return (
                  <tr key={r} className={cx("border-b border-line last:border-b-0", emphasis && "bg-sea-wash")}>
                    {row.map((cell, i) => (
                      <td key={i} className={cx("px-3 py-1.5 align-top", al(i), i === 0 && "font-medium")}>
                        <Inlines nodes={cell} lang={lang} />
                      </td>
                    ))}
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      );
    }
  }
}

export function Blocks({ blocks, lang }: { blocks: Block[]; lang: Lang }) {
  return (
    <>
      {blocks.map((b, i) => (
        <BlockView key={i} b={b} lang={lang} />
      ))}
    </>
  );
}

/** SSS: her H2 bir soru; ardındaki bloklar yanıt. Açılır-kapanır <details>. */
export function Faq({ blocks, lang }: { blocks: Block[]; lang: Lang }) {
  const groups = faqGroups(blocks);
  return (
    <div className="max-w-[760px] border-t border-line">
      {groups.map((g) => (
        <details key={g.id} id={g.id} className="group scroll-mt-32 border-b border-line">
          <summary className="flex min-h-12 cursor-pointer list-none items-start gap-3 py-3 pr-1 marker:content-none hover:text-sea [&::-webkit-details-marker]:hidden">
            <ChevronDown aria-hidden className="mt-1 size-4 shrink-0 text-ink-3 transition-transform group-open:rotate-180" />
            <span className="t-head text-[16px] leading-6">
              <Inlines nodes={g.q} lang={lang} />
            </span>
          </summary>
          <div className="pb-4 pl-7">
            <Blocks blocks={g.a} lang={lang} />
          </div>
        </details>
      ))}
    </div>
  );
}

export type FaqGroup = { id: string; q: Inline[]; plainQ: string; a: Block[] };

export function faqGroups(blocks: Block[]): FaqGroup[] {
  const out: FaqGroup[] = [];
  for (const b of blocks) {
    if (b.t === "h2") out.push({ id: b.id, q: b.c, plainQ: b.plain, a: [] });
    else out[out.length - 1]?.a.push(b);
  }
  return out;
}
