import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { fmt } from "@/i18n/format";
import { fill } from "@/i18n/l10n";
import type { OrderEvent, OrderStatus } from "@/data/types";
import { cx } from "@/lib/cx";

export const ORDER_FLOW: Exclude<OrderStatus, "cancelled">[] = [
  "confirmed",
  "proforma_sent",
  "payment_reported",
  "payment_confirmed",
  "in_production",
  "ready_to_ship",
  "shipped",
  "in_customs",
  "delivered",
];

/**
 * İmza öge 5 — Sipariş çizelgesi. Masaüstünde yatay, mobilde dikey durak çizgisi;
 * tamamlanan duraklar dolu, şimdiki durak `tag` halkalı. İptalde son durak kırmızı.
 */
export function OrderTimeline({
  number,
  status,
  events,
  lang,
  t,
  layout = "auto",
  className,
}: {
  number: string;
  status: OrderStatus;
  events: OrderEvent[];
  lang: Lang;
  t: Dict["order"];
  /** auto: mobilde dikey, md+ yatay */
  layout?: "auto" | "vertical" | "horizontal";
  className?: string;
}) {
  const f = fmt(lang);
  const at = new Map<OrderStatus, string>();
  for (const e of events) at.set(e.status, e.created_at);
  const cancelled = status === "cancelled";
  const lastDone = cancelled
    ? Math.max(-1, ...events.filter((e) => e.status !== "cancelled").map((e) => ORDER_FLOW.indexOf(e.status as never)))
    : ORDER_FLOW.indexOf(status);
  const h = layout === "horizontal" ? "" : layout === "vertical" ? "hidden" : "max-md:hidden";
  const v = layout === "vertical" ? "" : layout === "horizontal" ? "hidden" : "md:hidden";

  const state = (i: number) => (i < lastDone ? "done" : i === lastDone ? (cancelled ? "done" : "current") : "todo");
  const dot = (s: string) =>
    cx(
      "relative z-10 block size-3 shrink-0 rounded-full border-2",
      s === "done" && "border-sea bg-sea",
      s === "current" && "border-sea bg-sea ring-[3px] ring-tag",
      s === "todo" && "border-line bg-paper",
    );
  const srState = (s: string) => (s === "done" ? t.done : s === "current" ? t.current : t.pending);

  return (
    <div className={cx("min-w-0", className)}>
      {/* yatay */}
      <ol aria-label={fill(t.progress, { n: number })} className={cx("t-data grid text-xs", h)} style={{ gridTemplateColumns: `repeat(${ORDER_FLOW.length + (cancelled ? 1 : 0)}, minmax(0, 1fr))` }}>
        {ORDER_FLOW.map((st, i) => {
          const s = state(i);
          return (
            <li key={st} className="relative flex min-w-0 flex-col items-start pr-2" aria-current={s === "current" ? "step" : undefined}>
              {i > 0 && (
                <span aria-hidden className={cx("absolute top-[5px] h-0.5", i <= lastDone ? "bg-sea" : "bg-line")} style={{ left: "calc(-100% + 6px)", width: "100%" }} />
              )}
              <span aria-hidden className={dot(s)} />
              <span className={cx("mt-2 leading-4", s === "todo" ? "text-ink-3-text" : "text-ink", s === "current" && "font-semibold")}>
                {t.status[st]}
              </span>
              <span className="text-ink-3-text">{at.has(st) ? f.dateShort(at.get(st)!) : ""}</span>
              <span className="sr-only">({srState(s)})</span>
            </li>
          );
        })}
        {cancelled && (
          <li className="relative flex min-w-0 flex-col items-start" aria-current="step">
            <span aria-hidden className="absolute top-[5px] h-0.5 bg-line" style={{ left: "calc(-100% + 6px)", width: "100%" }} />
            <span aria-hidden className="relative z-10 block size-3 rounded-full border-2 border-signal bg-signal-ink" />
            <span className="mt-2 leading-4 font-semibold text-signal-ink">{t.status.cancelled}</span>
            <span className="text-ink-3-text">{at.has("cancelled") ? f.dateShort(at.get("cancelled")!) : ""}</span>
          </li>
        )}
      </ol>

      {/* dikey */}
      <ol aria-label={fill(t.progress, { n: number })} className={cx("t-data text-sm", v)}>
        {ORDER_FLOW.map((st, i) => {
          const s = state(i);
          const isLast = i === ORDER_FLOW.length - 1 && !cancelled;
          return (
            <li key={st} className="relative flex gap-3 pb-3 last:pb-0" aria-current={s === "current" ? "step" : undefined}>
              {!isLast && (
                <span aria-hidden className={cx("absolute top-3 bottom-0 left-[5px] w-0.5", i < lastDone ? "bg-sea" : "bg-line")} />
              )}
              <span aria-hidden className={cx(dot(s), "mt-1")} />
              <span className="flex min-w-0 flex-1 items-baseline justify-between gap-3">
                <span className={cx(s === "todo" ? "text-ink-3-text" : "text-ink", s === "current" && "font-semibold")}>{t.status[st]}</span>
                <span className="shrink-0 text-xs text-ink-3-text">{at.has(st) ? f.dateShort(at.get(st)!) : ""}</span>
              </span>
              <span className="sr-only">({srState(s)})</span>
            </li>
          );
        })}
        {cancelled && (
          <li className="relative flex gap-3" aria-current="step">
            <span aria-hidden className="mt-1 block size-3 shrink-0 rounded-full border-2 border-signal bg-signal-ink" />
            <span className="font-semibold text-signal-ink">{t.status.cancelled}</span>
          </li>
        )}
      </ol>
    </div>
  );
}
