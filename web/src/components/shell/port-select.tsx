"use client";

import { useTransition } from "react";
import { useRouter } from "next/navigation";
import { ChevronDown } from "lucide-react";
import { PORT_COOKIE, setPrefCookie } from "@/lib/prefs";
import { cx } from "@/lib/cx";

/**
 * Varış limanı seçici. Seçim çereze yazılır ve sunucu bileşenleri yenilenir
 * (list_products / estimate_landed_cost p_dest_port).
 */
export function PortSelect({
  ports,
  value,
  label,
  short,
  compact = false,
  disabled = false,
}: {
  ports: { code: string; name: string }[];
  value: string;
  label: string;
  short: string;
  compact?: boolean;
  disabled?: boolean;
}) {
  const router = useRouter();
  const [pending, start] = useTransition();
  return (
    <label className={cx("relative flex items-center", pending && "opacity-60")}>
      <span className={cx("t-narrow mr-2 text-xs text-ink-3-text", compact && "sr-only")}>{short}</span>
      <span className="sr-only">{label}</span>
      <select
        value={value}
        disabled={disabled}
        aria-busy={pending || undefined}
        onChange={(e) => {
          setPrefCookie(PORT_COOKIE, e.target.value);
          start(() => router.refresh());
        }}
        className={cx(
          "t-data h-11 cursor-pointer appearance-none rounded-box border border-line bg-paper pr-8 pl-2.5 text-sm font-semibold hover:border-ink-3 lg:h-9",
          compact ? "max-w-[9.5rem]" : "",
        )}
      >
        {ports.map((p) => (
          <option key={p.code} value={p.code}>
            {compact ? `${p.code}` : `${p.name} · ${p.code}`}
          </option>
        ))}
      </select>
      <ChevronDown aria-hidden className="pointer-events-none absolute right-2.5 size-4 text-ink-2" />
    </label>
  );
}
