"use client";

import Link from "next/link";
import { cx } from "@/lib/cx";
import type { NotifView } from "./describe";
import { NotifKindIcon } from "./icon";

/** Bildirim satırı (panel ve sayfa ortak). Hedefi varsa bağlantı, yoksa düğme. */
export function NotificationItem({
  view,
  unread,
  unreadLabel,
  time,
  onActivate,
  className,
}: {
  view: NotifView;
  unread: boolean;
  unreadLabel: string;
  time: string;
  onActivate: () => void;
  className?: string;
}) {
  const inner = (
    <>
      <span aria-hidden className="mt-0.5 flex size-8 shrink-0 items-center justify-center rounded-box border border-line bg-ground text-ink-2">
        <NotifKindIcon kind={view.icon} className="size-4" />
      </span>
      <span className="min-w-0 flex-1">
        {/* Başlık asıl bilgi (ör. siparişin yeni durumu): kesilmez, en çok iki satır. */}
        <span className="flex items-start justify-between gap-3">
          <span className={cx("line-clamp-2 min-w-0 text-[14px] leading-5", unread ? "font-semibold text-ink" : "font-medium text-ink-2")}>
            {unread && <span className="sr-only">{unreadLabel}: </span>}
            {view.title}
          </span>
          <time className="t-data shrink-0 pt-0.5 text-xs text-ink-3-text">{time}</time>
        </span>
        <span className="mt-0.5 line-clamp-2 block text-[13px] leading-[18px] text-ink-2">{view.body}</span>
      </span>
      <span aria-hidden className={cx("mt-2 size-2 shrink-0 rounded-tag", unread ? "bg-signal" : "bg-transparent")} />
    </>
  );
  const cls = cx(
    "flex w-full items-start gap-3 px-4 py-3 text-left hover:bg-ground focus-visible:bg-ground focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-sea",
    unread && "bg-sea-wash/50",
    className,
  );
  if (!view.href) {
    return (
      <button type="button" onClick={onActivate} className={cls}>
        {inner}
      </button>
    );
  }
  return (
    <Link href={view.href} onClick={onActivate} className={cls}>
      {inner}
    </Link>
  );
}
