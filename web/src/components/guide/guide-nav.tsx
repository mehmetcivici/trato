import Link from "next/link";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import type { Block } from "@/lib/markdown";
import { GUIDE_SLUGS } from "@/lib/guide-slugs";
import { cx } from "@/lib/cx";

/**
 * Rehber gezinmesi. Masaüstü (lg+): sol sütun — rehber listesi + "Bu sayfada" içindekiler (yapışkan).
 * Mobil: yatay kayan rehber sekmeleri + kapalı <details> içindekiler.
 */
export function GuideNav({ lang, t, current, blocks }: { lang: Lang; t: Dict; current?: string; blocks?: Block[] }) {
  const heads = (blocks ?? []).filter((b): b is Extract<Block, { t: "h2" | "h3" }> => b.t === "h2" || b.t === "h3");
  const toc = heads.length > 1 ? heads : [];
  const list = (cls: string, row: string) => (
    <ul className={cls}>
      {GUIDE_SLUGS.map((s) => {
        const on = s === current;
        return (
          <li key={s} className="flex">
            <Link
              href={`/${lang}/ayuda/${s}`}
              aria-current={on ? "page" : undefined}
              className={cx(row, on ? "border-sea font-semibold text-ink" : "border-transparent text-ink-2 hover:text-ink")}
            >
              {t.guide.topics[s]}
            </Link>
          </li>
        );
      })}
    </ul>
  );
  return (
    <>
      <nav aria-label={t.guide.title} className="-mx-4 mb-4 overflow-x-auto border-b border-line px-4 lg:hidden">
        {list("flex w-max gap-4", "t-narrow block whitespace-nowrap border-b-2 py-3 text-sm")}
      </nav>
      {toc.length > 0 ? (
        <details className="mb-4 rounded-box border border-line bg-paper lg:hidden">
          <summary className="t-narrow flex min-h-11 cursor-pointer items-center px-3 text-sm font-semibold">{t.guide.onThisPage}</summary>
          <TocList items={toc} />
        </details>
      ) : null}
      <aside className="sticky top-32 hidden self-start lg:block">
        <nav aria-label={t.guide.title}>
          <p className="t-narrow mb-2 text-xs font-semibold text-ink-3-text">{t.guide.title}</p>
          {list("border-l border-line", "t-narrow -ml-px block border-l-2 py-1 pr-2 pl-3 text-sm")}
        </nav>
        {toc.length > 0 ? (
          <nav aria-label={t.guide.onThisPage} className="mt-6">
            <p className="t-narrow mb-2 text-xs font-semibold text-ink-3-text">{t.guide.onThisPage}</p>
            <TocList items={toc} />
          </nav>
        ) : null}
      </aside>
    </>
  );
}

function TocList({ items }: { items: Extract<Block, { t: "h2" | "h3" }>[] }) {
  return (
    <ul className="px-3 pb-1 lg:space-y-0.5 lg:px-0 lg:pb-0">
      {items.map((h) => (
        <li key={h.id}>
          <a
            href={`#${h.id}`}
            className={cx("t-narrow block py-[13px] text-[13px] leading-[18px] text-ink-2 hover:text-sea lg:py-0.5", h.t === "h3" && "pl-3 text-ink-3-text")}
          >
            {h.plain}
          </a>
        </li>
      ))}
    </ul>
  );
}
