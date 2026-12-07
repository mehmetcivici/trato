"use client";

import Link from "next/link";
import { useSelectedLayoutSegment } from "next/navigation";
import { BadgeCheck } from "lucide-react";
import { cx } from "@/lib/cx";

export type ConversationListEntry = {
  id: string;
  name: string;
  place: string;
  verified: boolean;
  verifiedLabel: string;
  preview: string;
  previewLang: string | null;
  kindLabel: string | null;
  time: string;
  iso: string;
  unread: number;
  unreadLabel: string;
};

/** Konuşma listesi; açık konuşma (layout segmenti) vurgulanır. */
export function ConversationList({ items, base, label }: { items: ConversationListEntry[]; base: string; label: string }) {
  const active = useSelectedLayoutSegment();
  return <ConversationListLinks items={items} base={base} label={label} active={active} />;
}

export function ConversationListLinks({
  items,
  base,
  label,
  active = null,
}: {
  items: ConversationListEntry[];
  base: string;
  label: string;
  active?: string | null;
}) {
  return (
    <ul aria-label={label} className="divide-y divide-line">
      {items.map((c) => {
        const on = active === c.id;
        return (
          <li key={c.id}>
            <Link
              href={`${base}/${c.id}`}
              aria-current={on ? "page" : undefined}
              className={cx(
                "relative block px-4 py-3",
                on ? "bg-sea-wash before:absolute before:inset-y-0 before:left-0 before:w-[3px] before:bg-sea" : "hover:bg-ground",
              )}
            >
              <span className="flex items-baseline justify-between gap-3">
                <span className={cx("truncate text-[15px]", c.unread ? "font-semibold" : "font-medium")}>{c.name}</span>
                <time dateTime={c.iso} className={cx("t-data shrink-0 text-xs", c.unread ? "font-semibold text-signal-ink" : "text-ink-3-text")}>
                  {c.time}
                </time>
              </span>
              <span className="mt-0.5 flex items-center justify-between gap-3">
                <span className={cx("truncate text-sm", c.unread ? "text-ink" : "text-ink-2")}>
                  {c.kindLabel && <span className="t-narrow mr-1 font-semibold text-sea">{c.kindLabel}</span>}
                  <span lang={c.previewLang ?? undefined}>{c.preview}</span>
                </span>
                {c.unread > 0 && (
                  <span className="t-data inline-flex h-5 min-w-5 shrink-0 items-center justify-center rounded-tag bg-signal-ink px-1 text-xs font-bold text-paper">
                    <span aria-hidden>{c.unread}</span>
                    <span className="sr-only">{c.unreadLabel}</span>
                  </span>
                )}
              </span>
              <span className="t-data mt-0.5 flex items-center gap-1 text-xs text-ink-3-text">
                {c.place}
                {c.verified && (
                  <>
                    <BadgeCheck aria-hidden className="size-3.5 text-ok-ink" />
                    <span className="sr-only">{c.verifiedLabel}</span>
                  </>
                )}
              </span>
            </Link>
          </li>
        );
      })}
    </ul>
  );
}
