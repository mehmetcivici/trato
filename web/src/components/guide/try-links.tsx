import { Suspense } from "react";
import Link from "next/link";
import { ArrowRight } from "lucide-react";
import { data } from "@/data";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { l10n } from "@/i18n/l10n";
import { fmt } from "@/i18n/format";
import { LandedTag } from "@/components/trade/price-tag";
import { portOf } from "@/lib/ports";

/** Rehberden araçlara kısa yollar: hesaplayıcılı bir ürün, fotoğraf lisansları. */
const ROW = "flex min-h-14 items-center gap-3 border-b border-line px-3 py-2 last:border-b-0 hover:bg-ground";

export function ToolLinks({ lang, t }: { lang: Lang; t: Dict }) {
  return (
    <section aria-labelledby="tools" className="mt-10 max-w-[760px]">
      <h2 id="tools" className="t-head mb-2 text-[16px]">
        {t.guide.toolsTitle}
      </h2>
      <div className="overflow-hidden rounded-box border border-line bg-paper">
        <ProductRow lang={lang} t={t} />
        <Row href={`/${lang}/creditos`} title={t.guide.tryCredits} text={t.guide.tryCreditsText} cta={t.guide.open} />
      </div>
    </section>
  );
}

function Row({ href, title, text, cta }: { href: string; title: string; text: string; cta: string }) {
  return (
    <Link href={href} className={ROW}>
      <span className="min-w-0 flex-1">
        <span className="block text-[14px] leading-5 font-semibold">{title}</span>
        <span className="block text-[13px] leading-[18px] text-ink-2">{text}</span>
      </span>
      <span className="t-narrow flex shrink-0 items-center gap-1 text-sm font-semibold text-sea">
        {cta}
        <ArrowRight aria-hidden className="size-4" />
      </span>
    </Link>
  );
}


function ProductRow({ lang, t }: { lang: Lang; t: Dict }) {
  return (
    <Suspense fallback={<div className="h-14 border-b border-line bg-ground" />}>
      <ProductRowLive lang={lang} t={t} />
    </Suspense>
  );
}

async function ProductRowLive({ lang, t }: { lang: Lang; t: Dict }) {
  const db = data();
  const [ports, hit] = await Promise.all([db.listPorts(), db.listProducts({ query: "espagueti", limit: 1 })]);
  const p = hit[0] ?? (await db.listProducts({ limit: 1 }))[0];
  if (!p) return null;
  const f = fmt(lang);
  const dest = portOf(ports, p.dest_port);
  return (
    <Link href={`/${lang}/producto/${p.slug}`} className={ROW}>
      <span className="min-w-0 flex-1">
        <span className="block text-[14px] leading-5 font-semibold">{t.guide.tryProduct}</span>
        <span className="block truncate text-[13px] leading-[18px] text-ink-2">
          {l10n(p.title, lang)} · FOB {f.usd(p.price_moq_usd)}
        </span>
      </span>
      {p.landed_unit_usd != null ? (
        <LandedTag amount={p.landed_unit_usd} portName={dest.name} portCode={dest.code} t={t.price} lang={lang} size="sm" className="hidden sm:inline-flex" />
      ) : null}
      <span className="t-narrow flex shrink-0 items-center gap-1 text-sm font-semibold text-sea">
        {t.guide.open}
        <ArrowRight aria-hidden className="size-4" />
      </span>
    </Link>
  );
}
