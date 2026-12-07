import type { ReactNode } from "react";
import { TriangleExclamationPoint } from "lucide-react";
import { cx } from "@/lib/cx";

/** Başlık ögesi: sayfanın tek içeriği olduğunda (404, bulunamadı, hata) `h1` verilir. */
type TitleAs = "p" | "h1" | "h2";

/** Boş durum: ne olmadığını ve ne yapılacağını söyler. */
export function EmptyState({
  title,
  text,
  action,
  className,
  titleAs: Title = "p",
}: {
  title: ReactNode;
  text?: ReactNode;
  action?: ReactNode;
  className?: string;
  titleAs?: TitleAs;
}) {
  return (
    <div className={cx("rounded-box border border-line bg-paper px-4 py-6 sm:px-6", className)}>
      <Title className="t-head text-base">{title}</Title>
      {text && <p className="mt-1 max-w-prose text-sm text-ink-2">{text}</p>}
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
}

export function ErrorState({
  title,
  text,
  action,
  className,
  titleAs: Title = "p",
}: {
  title: ReactNode;
  text?: ReactNode;
  action?: ReactNode;
  className?: string;
  titleAs?: TitleAs;
}) {
  return (
    <div role="alert" className={cx("flex gap-3 rounded-box border border-signal/40 bg-paper px-4 py-4", className)}>
      <TriangleExclamationPoint aria-hidden className="mt-0.5 size-5 shrink-0 text-signal-ink" />
      <div className="min-w-0">
        <Title className="font-semibold">{title}</Title>
        {text && <p className="mt-0.5 text-sm text-ink-2">{text}</p>}
        {action && <div className="mt-3">{action}</div>}
      </div>
    </div>
  );
}

/** Yükleniyor iskeleti: düz `line` bloklar, hafif nabız. */
export function Skeleton({ className }: { className?: string }) {
  return <span aria-hidden className={cx("block animate-pulse rounded-tag bg-line/70", className)} />;
}

/** Ekran okuyucu için "yükleniyor" duyurusu + iskelet. */
export function Loading({ label, children, className }: { label: string; children: ReactNode; className?: string }) {
  return (
    <div role="status" aria-live="polite" className={className}>
      <span className="sr-only">{label}</span>
      {children}
    </div>
  );
}
