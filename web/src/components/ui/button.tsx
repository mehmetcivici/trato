import type { ButtonHTMLAttributes } from "react";
import { cx } from "@/lib/cx";

export type ButtonVariant = "primary" | "secondary" | "quiet" | "danger";
export type ButtonSize = "sm" | "md" | "lg";

/**
 * Düğmeler dikdörtgen: dolu `sea` (birincil) ya da çizgili. Köşe 4 px.
 * Bağlantıların düğme gibi görünmesi için de kullanılır: <Link className={buttonClass(...)}>.
 * Dokunmatik düzende (lg altı) sm ve md 44 px yüksekliğindedir (BRIEF §3: dokunma hedefi ≥ 44).
 */
export function buttonClass({
  variant = "primary",
  size = "md",
  full = false,
}: { variant?: ButtonVariant; size?: ButtonSize; full?: boolean } = {}) {
  return cx(
    "inline-flex select-none items-center justify-center gap-2 whitespace-nowrap rounded-box border font-semibold",
    "transition-colors duration-100 disabled:cursor-not-allowed disabled:opacity-50 aria-disabled:pointer-events-none aria-disabled:opacity-50",
    size === "sm" && "h-11 px-3 text-sm lg:h-8",
    size === "md" && "h-11 px-4 text-[14px] lg:h-10",
    size === "lg" && "h-12 px-5 text-base",
    variant === "primary" && "border-sea bg-sea text-paper hover:border-sea-deep hover:bg-sea-deep",
    variant === "secondary" && "border-sea bg-paper text-sea hover:bg-sea-wash",
    variant === "quiet" && "border-line bg-paper text-ink hover:border-ink-3",
    variant === "danger" && "border-line bg-paper text-signal-ink hover:border-signal",
    full && "w-full",
  );
}

export function Button({
  variant,
  size,
  full,
  busy,
  className,
  type = "button",
  ...rest
}: ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: ButtonVariant;
  size?: ButtonSize;
  full?: boolean;
  busy?: boolean;
}) {
  return (
    <button
      type={type}
      aria-busy={busy || undefined}
      className={cx(buttonClass({ variant, size, full }), busy && "cursor-progress", className)}
      {...rest}
    />
  );
}
