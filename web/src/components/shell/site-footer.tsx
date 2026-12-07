import { Suspense } from "react";
import Link from "next/link";
import { data } from "@/data";
import { brand } from "@/config/brand";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill } from "@/i18n/l10n";
import { GUIDE_SLUGS } from "@/lib/guide-slugs";
import { LangLinks, LangSwitch } from "./lang-switch";

/**
 * Alt bilgi (tüm sayfalar): rehber bağlantıları, dil, BCV kuru + tarihi, fotoğraf lisansları, yasal not.
 * İki-üç satır yoğunluğunda. Mobilde alt gezinme çubuğunun altında kalmasın diye alt boşluk bırakır.
 */
export function SiteFooter({ lang, t }: { lang: Lang; t: Dict }) {
  const langProps = { current: lang, label: t.lang.label, names: t.lang.names };
  // Mobilde satır 44 px (dokunma hedefi); masaüstünde sık satır.
  const link = "t-narrow inline-flex min-h-11 items-center text-[13px] text-ink-2 hover:text-ink hover:underline underline-offset-2 lg:min-h-0";
  return (
    <footer aria-label={t.footer.label} className="border-t border-line bg-paper pb-[calc(5rem+env(safe-area-inset-bottom))] lg:pb-0">
      <div className="mx-auto flex max-w-[1440px] flex-col gap-3 px-4 py-4 lg:px-6">
        <div className="flex flex-wrap items-center justify-between gap-x-6 gap-y-3">
          <nav aria-label={t.footer.guides} className="min-w-0">
            <ul className="flex flex-wrap gap-x-4 lg:gap-y-1">
              {GUIDE_SLUGS.map((s) => (
                <li key={s}>
                  <Link href={`/${lang}/ayuda/${s}`} className={link}>
                    {t.guide.topics[s]}
                  </Link>
                </li>
              ))}
              <li>
                {/* Önyükleme yok: tamamen statik sayfa, önyüklemesi tüm lisans listesini taşıyor (≈60 KB) ve her sayfada alt bilgi görününce iniyordu. */}
                <Link href={`/${lang}/creditos`} prefetch={false} className={link}>
                  {t.footer.photos}
                </Link>
              </li>
            </ul>
          </nav>
          <div className="flex items-center gap-4">
            <Suspense fallback={null}>
              <FooterFx lang={lang} t={t} />
            </Suspense>
            <Suspense fallback={<LangLinks {...langProps} />}>
              <LangSwitch {...langProps} />
            </Suspense>
          </div>
        </div>
        <p className="max-w-[90ch] text-xs leading-4 text-ink-3-text">
          {fill(t.footer.legal, { brand: brand.name })} <span className="t-data">© {brand.name}</span>
        </p>
      </div>
    </footer>
  );
}

async function FooterFx({ lang, t }: { lang: Lang; t: Dict }) {
  const fx = await data().getFxRate().catch(() => null);
  if (!fx) return null;
  const f = fmt(lang);
  return (
    <p className="t-data text-[13px] text-ink-2">
      {fill(t.fx.line, { rate: f.dec2(fx.rate) })} <span className="text-ink-3-text">{fill(t.fx.asOf, { date: f.date(fx.fetched_at) })}</span>
    </p>
  );
}
