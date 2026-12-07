import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill } from "@/i18n/l10n";
import { cx } from "@/lib/cx";

/**
 * İmza öge 1 — Fiyat etiketi.
 * FOB fiyatı sade yazı; indirilmiş maliyet sarı, sol kenarı çentikli etiket içinde:
 * "≈ $4,82 puesto en La Guaira".
 */
export function LandedTag({
  amount,
  portName,
  portCode,
  t,
  lang,
  size = "md",
  className,
}: {
  amount: number;
  portName: string;
  /** Verilirse dar kapsayıcıda (@container < 210px) ad yerine kod yazılır. */
  portCode?: string;
  t: Dict["price"];
  lang: Lang;
  size?: "sm" | "md" | "lg";
  className?: string;
}) {
  const f = fmt(lang);
  return (
    <span
      className={cx(
        "notch-tag t-data inline-flex max-w-full flex-wrap items-baseline gap-x-1 bg-tag text-ink",
        size === "sm" && "py-0.5 pr-1.5 pl-3 text-xs",
        size === "md" && "py-1 pr-2 pl-3.5 text-sm",
        size === "lg" && "py-1.5 pr-3 pl-4 text-base",
        className,
      )}
      title={fill(t.landedLabel, { port: portName })}
    >
      <span className="font-bold whitespace-nowrap">≈ {f.usd(amount)}</span>
      {portCode ? (
        <>
          {/* Dar kartta kod yazılır ve kesilmez: sığmazsa tutarın altına iner. */}
          <span className="whitespace-nowrap @[210px]:hidden">{fill(t.landed, { port: portCode })}</span>
          <span className="hidden truncate @[210px]:inline">{fill(t.landed, { port: portName })}</span>
        </>
      ) : (
        <span className="truncate">{fill(t.landed, { port: portName })}</span>
      )}
    </span>
  );
}

export function PriceTag({
  fob,
  unitShort,
  landed,
  portName,
  portCode,
  fobPortCode,
  t,
  lang,
  size = "md",
  className,
}: {
  fob: number;
  unitShort: string;
  landed: number | null;
  portName: string;
  /** Dar kartlarda etiket için varış limanı kodu. */
  portCode?: string;
  /** Verilirse "FOB TRMER" yazılır. */
  fobPortCode?: string;
  t: Dict["price"];
  lang: Lang;
  size?: "sm" | "md" | "lg";
  className?: string;
}) {
  const f = fmt(lang);
  return (
    <div className={cx("flex min-w-0 flex-col items-start", size === "lg" ? "gap-2" : "gap-1", className)}>
      {/* Dar kartta "/pza · FOB TRMER" fiyatın altına iner; kart kenarında kesilmez. */}
      <p className="flex flex-wrap items-baseline gap-x-1.5 whitespace-nowrap">
        <span
          className={cx(
            "tnum font-semibold tracking-tight",
            size === "sm" && "text-[17px] leading-6",
            size === "md" && "text-xl",
            size === "lg" && "t-head text-[28px] leading-8",
          )}
        >
          {f.usd(fob)}
        </span>
        <span className={cx("t-narrow text-ink-2", size === "lg" ? "text-sm" : "text-xs")}>
          /{unitShort} · {fobPortCode ? fill(t.fobAt, { port: fobPortCode }) : t.fob}
        </span>
      </p>
      {landed != null && <LandedTag amount={landed} portName={portName} portCode={portCode} t={t} lang={lang} size={size} />}
    </div>
  );
}
