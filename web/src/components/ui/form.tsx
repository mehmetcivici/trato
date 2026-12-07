import type { InputHTMLAttributes, ReactNode, SelectHTMLAttributes, TextareaHTMLAttributes } from "react";
import { ChevronDown } from "lucide-react";
import { cx } from "@/lib/cx";

/**
 * Girdi kutusu: 1 px çizgi, 4 px köşe, odakta `sea` çerçeve.
 * Yükseklik: dokunmatik (lg altı) 44 px, masaüstü 40 px. Yazı mobilde 16 px — iOS Safari 16 px altı
 * girdide odaklanınca sayfayı yakınlaştırıyor. `height: false` → yüksekliği çağıran verir (çok satırlı, tablo içi).
 */
export const inputClass = (invalid?: boolean, height = true) =>
  cx(
    height && "h-11 lg:h-10",
    "w-full min-w-0 rounded-box border bg-paper px-3 text-[16px] text-ink placeholder:text-ink-3-text lg:text-[14px]",
    "field-focus",
    "disabled:bg-ground disabled:text-ink-3-text",
    invalid ? "border-signal" : "border-line hover:border-ink-3",
  );

export function Field({
  id,
  label,
  hint,
  error,
  optional,
  children,
  className,
}: {
  id: string;
  label: ReactNode;
  hint?: ReactNode;
  error?: ReactNode;
  optional?: string;
  children: ReactNode;
  className?: string;
}) {
  return (
    <div className={cx("flex min-w-0 flex-col gap-1", className)}>
      <label htmlFor={id} className="text-sm font-medium text-ink">
        {label}
        {optional && <span className="t-narrow ml-1 font-normal text-ink-3-text">({optional})</span>}
      </label>
      {children}
      {error ? (
        <p id={`${id}-error`} className="text-xs text-signal-ink" role="alert">
          {error}
        </p>
      ) : hint ? (
        <p id={`${id}-hint`} className="text-xs text-ink-3-text">
          {hint}
        </p>
      ) : null}
    </div>
  );
}

export function Input({ invalid, className, ...rest }: InputHTMLAttributes<HTMLInputElement> & { invalid?: boolean }) {
  return <input aria-invalid={invalid || undefined} className={cx(inputClass(invalid), className)} {...rest} />;
}

/** Sağında birim yazan sayı girdisi: [ 1.000 | pza ] */
export function InputWithSuffix({
  suffix,
  invalid,
  className,
  ...rest
}: InputHTMLAttributes<HTMLInputElement> & { suffix: ReactNode; invalid?: boolean }) {
  return (
    <div
      className={cx(
        "field-focus-within flex h-11 min-w-0 items-stretch overflow-hidden rounded-box border bg-paper lg:h-10",
        invalid ? "border-signal" : "border-line hover:border-ink-3",
        className,
      )}
    >
      <input
        aria-invalid={invalid || undefined}
        className="t-data min-w-0 flex-1 bg-transparent px-3 text-[16px] focus:outline-none lg:text-[15px]"
        {...rest}
      />
      <span className="t-narrow flex items-center border-l border-line bg-ground px-3 text-sm text-ink-2">{suffix}</span>
    </div>
  );
}

export function Select({
  invalid,
  className,
  children,
  ...rest
}: SelectHTMLAttributes<HTMLSelectElement> & { invalid?: boolean }) {
  return (
    <div className={cx("relative min-w-0", className)}>
      <select
        aria-invalid={invalid || undefined}
        className={cx(inputClass(invalid), "cursor-pointer appearance-none pr-9")}
        {...rest}
      >
        {children}
      </select>
      <ChevronDown aria-hidden className="pointer-events-none absolute top-1/2 right-3 size-4 -translate-y-1/2 text-ink-2" />
    </div>
  );
}

export function Textarea({ invalid, className, ...rest }: TextareaHTMLAttributes<HTMLTextAreaElement> & { invalid?: boolean }) {
  return (
    <textarea
      aria-invalid={invalid || undefined}
      className={cx(inputClass(invalid, false), "min-h-24 py-2 leading-5", className)}
      {...rest}
    />
  );
}

export function Checkbox({ label, className, ...rest }: InputHTMLAttributes<HTMLInputElement> & { label: ReactNode }) {
  return (
    <label className={cx("inline-flex cursor-pointer items-center gap-2 text-sm text-ink", className)}>
      <input type="checkbox" className="size-4 cursor-pointer accent-sea" {...rest} />
      {label}
    </label>
  );
}
