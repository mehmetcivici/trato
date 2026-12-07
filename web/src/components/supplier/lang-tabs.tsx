"use client";

import { useId, useState, type ReactNode } from "react";
import { cx } from "@/lib/cx";

export type TextLang = "tr" | "es" | "en";
export const TEXT_LANGS: TextLang[] = ["tr", "es", "en"];

/**
 * Üç dilli metin sekmeleri. Tüm paneller DOM'da kalır (yalnız `hidden`), böylece form gönderiminde
 * üç dilin alanları birlikte gider. Sekme etiketinde eksik dil işaretlenir; çeviri üretilmez.
 */
export function LangTabs({
  label,
  names,
  filled,
  required,
  requiredLabel,
  missingLabel,
  invalid,
  children,
}: {
  label: string;
  names: Record<TextLang, string>;
  /** Dil dolu mu (sekme durumu için) */
  filled: Record<TextLang, boolean>;
  required?: TextLang[];
  requiredLabel: string;
  missingLabel: string;
  /** Hatalı alan içeren diller (sekme kırmızı) */
  invalid?: Partial<Record<TextLang, boolean>>;
  children: (lang: TextLang) => ReactNode;
}) {
  const [active, setActive] = useState<TextLang>("tr");
  const base = useId();
  const onKey = (e: React.KeyboardEvent, i: number) => {
    if (e.key !== "ArrowRight" && e.key !== "ArrowLeft") return;
    e.preventDefault();
    const next = TEXT_LANGS[(i + (e.key === "ArrowRight" ? 1 : TEXT_LANGS.length - 1)) % TEXT_LANGS.length];
    setActive(next);
    document.getElementById(`${base}-tab-${next}`)?.focus();
  };
  return (
    <div>
      <div role="tablist" aria-label={label} className="flex border-b border-line">
        {TEXT_LANGS.map((l, i) => {
          const sel = active === l;
          const req = required?.includes(l);
          const state = invalid?.[l] ? "invalid" : filled[l] ? "ok" : req ? "required" : "missing";
          return (
            <button
              key={l}
              id={`${base}-tab-${l}`}
              type="button"
              role="tab"
              aria-selected={sel}
              aria-controls={`${base}-panel-${l}`}
              tabIndex={sel ? 0 : -1}
              onClick={() => setActive(l)}
              onKeyDown={(e) => onKey(e, i)}
              className={cx(
                "relative -mb-px flex h-11 items-center gap-1.5 border-b-2 px-3 text-sm font-medium lg:h-10",
                sel ? "border-sea text-ink" : "border-transparent text-ink-2 hover:text-ink",
              )}
            >
              <span className="t-narrow font-semibold">{l.toUpperCase()}</span>
              <span className="hidden sm:inline">{names[l]}</span>
              {state !== "ok" && (
                <span
                  className={cx(
                    "t-narrow rounded-tag px-1 text-[11px] leading-4",
                    state === "invalid" || state === "required" ? "bg-signal-ink text-paper" : "bg-ground text-ink-2",
                  )}
                >
                  {state === "missing" ? missingLabel : requiredLabel}
                </span>
              )}
            </button>
          );
        })}
      </div>
      {TEXT_LANGS.map((l) => (
        <div
          key={l}
          id={`${base}-panel-${l}`}
          role="tabpanel"
          aria-labelledby={`${base}-tab-${l}`}
          hidden={active !== l}
          className="pt-3"
        >
          {children(l)}
        </div>
      ))}
    </div>
  );
}
