import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fill, plural } from "@/i18n/l10n";
import { cx } from "@/lib/cx";

type P = { code: string; name: string };

/**
 * İmza öge 3 — Rota şeridi: `Mersin TRMER ──── 24 días ──── La Guaira VELAG`, tek satır.
 * Dar kapsayıcıda (container query) yalnız liman kodları kalır.
 */
export function RouteStrip({
  origin,
  dest,
  days,
  t,
  days_t,
  lang,
  size = "md",
  className,
}: {
  origin: P;
  dest: P;
  days: number;
  t: Dict["route"];
  days_t: Dict["common"]["days"];
  lang: Lang;
  size?: "sm" | "md";
  className?: string;
}) {
  const d = plural(lang, days, days_t);
  const end = (p: P, align: "start" | "end") => (
    <span className={cx("flex min-w-0 items-baseline gap-1.5", align === "end" && "flex-row-reverse")}>
      <span className="hidden truncate font-semibold @[300px]:inline">{p.name}</span>
      <span className="t-data shrink-0 text-ink-2 @[300px]:text-ink-3-text">{p.code}</span>
    </span>
  );
  return (
    <div className={cx("@container min-w-0", className)}>
      <p className={cx("flex items-center gap-2 whitespace-nowrap", size === "sm" ? "text-xs" : "text-sm")}>
        <span className="sr-only">
          {fill(t.aria, { from: `${origin.name} (${origin.code})`, to: `${dest.name} (${dest.code})`, days: d })}
        </span>
        <span aria-hidden className="contents">
          {end(origin, "start")}
          {/* Orta kısım gün yazısından dar olamaz (min-w-fit); yer kalmazsa uçlardaki liman adları kısalır. */}
          <span className="flex min-w-fit flex-1 items-center gap-1.5">
            <span className="h-px min-w-2 flex-1 bg-ink-3" />
            <span className="t-data shrink-0 text-ink-2">{d}</span>
            <span className="h-px min-w-2 flex-1 bg-ink-3" />
            <span className="-ml-1.5 size-0 border-y-[3.5px] border-l-[5px] border-y-transparent border-l-ink-3" />
          </span>
          {end(dest, "end")}
        </span>
      </p>
    </div>
  );
}
