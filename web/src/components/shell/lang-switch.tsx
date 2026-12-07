"use client";

import Link from "next/link";
import { usePathname, useSearchParams } from "next/navigation";
import { LANG_COOKIE, langs, type Lang } from "@/i18n/config";
import { setPrefCookie } from "@/lib/prefs";
import { cx } from "@/lib/cx";

type Props = { current: Lang; label: string; names: Record<Lang, string> };

/** ES · TR · EN — aynı sayfanın diğer dildeki adresine bağlantı; seçim çereze yazılır. */
export function LangSwitch(props: Props) {
  const pathname = usePathname() ?? `/${props.current}`;
  const qs = useSearchParams()?.toString();
  const rest = pathname.replace(/^\/(es|tr|en)(?=\/|$)/, "") + (qs ? `?${qs}` : "");
  return <LangLinks {...props} rest={rest} />;
}

/** Suspense yedeği ve hook'suz kullanım: dilin ana sayfasına bağlar. */
export function LangLinks({ current, label, names, rest = "" }: Props & { rest?: string }) {
  return (
    <nav aria-label={label} className="flex items-center">
      <ul className="flex h-11 items-stretch overflow-hidden rounded-box border border-line lg:h-9">
        {langs.map((l) => (
          <li key={l} className="flex border-l border-line first:border-l-0">
            <Link
              href={`/${l}${rest}`}
              prefetch={false}
              hrefLang={l}
              lang={l}
              title={names[l]}
              aria-current={l === current ? "true" : undefined}
              onClick={() => setPrefCookie(LANG_COOKIE, l)}
              className={cx(
                "t-data flex w-10 items-center justify-center text-xs font-semibold uppercase lg:w-9",
                l === current ? "bg-ink text-paper" : "bg-paper text-ink-2 hover:bg-ground hover:text-ink",
              )}
            >
              <span aria-hidden>{l}</span>
              <span className="sr-only">{names[l]}</span>
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}
