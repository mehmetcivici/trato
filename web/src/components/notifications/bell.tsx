"use client";

import { useEffect, useId, useRef, useState, useTransition } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { Bell, CheckCheck } from "lucide-react";
import { markAllNotificationsReadAction, markNotificationReadAction } from "@/actions/notifications";
import type { NotificationRow } from "@/data/account-types";
import type { Lang } from "@/i18n/config";
import { plural } from "@/i18n/l10n";
import { relativeTime } from "@/i18n/labels";
import { withBrowserClient } from "@/lib/supabase/browser-lazy";
import { cx } from "@/lib/cx";
import { describeNotification, type NotifText } from "./describe";
import { NotificationItem } from "./item";
import { safeAction } from "@/lib/safe-action";
import { startLive, whenOnline } from "@/lib/live-channel";

/** Zil simgesi (sayaçsız): Suspense yedeği ve oturumsuz durum için hook'suz. */
export function BellStatic({ label }: { label: string }) {
  return (
    <span aria-hidden title={label} className="flex size-11 items-center justify-center rounded-box text-ink-2 lg:size-9">
      <Bell className="size-[18px]" strokeWidth={1.75} />
    </span>
  );
}

/**
 * Üst çubuk zili: okunmamış sayısı + son 10 bildirim paneli. Veri sunucudan gelir; yeni bildirimde
 * `LiveSync` (Realtime) sayfayı tazeler ve sayaç/panel güncellenir. Okundu işareti iyimserdir.
 * Klavye: düğme paneli açar ve odağı panele taşır; Esc kapatır ve odağı düğmeye geri verir; odak dışarı çıkınca kapanır.
 */
export function NotificationBell({
  lang,
  items,
  unread,
  t,
  href,
}: {
  lang: Lang;
  items: NotificationRow[];
  unread: number;
  t: NotifText;
  href: string;
}) {
  const router = useRouter();
  const pathname = usePathname();
  const [openedAt, setOpenedAt] = useState<string | null>(null);
  const [now, setNow] = useState<Date | null>(null);
  const [readIds, setReadIds] = useState<ReadonlySet<string>>(new Set());
  const [allKey, setAllKey] = useState<string | null>(null);
  const [, start] = useTransition();
  const root = useRef<HTMLDivElement>(null);
  const button = useRef<HTMLButtonElement>(null);
  const panel = useRef<HTMLDivElement>(null);
  const panelId = useId();

  const open = openedAt !== null && openedAt === pathname;
  const key = `${unread}:${items.map((i) => i.id + (i.read_at ? "r" : "u")).join(",")}`;
  const allRead = allKey === key;
  const isUnread = (n: NotificationRow) => !n.read_at && !allRead && !readIds.has(n.id);
  const count = allRead ? 0 : Math.max(0, unread - items.filter((n) => !n.read_at && readIds.has(n.id)).length);
  const n10 = t.notif;

  // Realtime: yeni bildirim ya da okundu değişikliği → sunucu bileşenlerini tazele (zil, hesap rozeti, sayfa).
  // RLS: yalnız kendi satırları gelir. Oturum belirteci abonelikten önce Realtime'a verilir (lib/supabase/browser.ts).
  // supabase-js kabuk paketine girmesin diye istemci tembel yüklenir (lib/supabase/browser-lazy.ts).
  useEffect(
    () =>
      withBrowserClient((sb) => {
        let timer: ReturnType<typeof setTimeout> | undefined;
        const refresh = () => {
          clearTimeout(timer);
          timer = setTimeout(whenOnline(() => router.refresh()), 250);
        };
        // abonelik reddinde yeniden dener; yeniden katılınca / çevrimiçi olunca kaçanlar için tazeler (lib/live-channel.ts)
        const stop = startLive({
          name: "trato-notifications",
          open: (topic, onStatus) =>
            sb
              .channel(topic)
              .on("postgres_changes", { event: "*", schema: "public", table: "notifications" }, refresh)
              .subscribe((s) => onStatus(s)),
          close: (ch) => void sb.removeChannel(ch),
          onCatchUp: refresh,
        });
        return () => {
          clearTimeout(timer);
          stop();
        };
      }),
    [router],
  );

  useEffect(() => {
    if (!open) return;
    panel.current?.focus();
    const away = (e: PointerEvent) => {
      if (root.current && !root.current.contains(e.target as Node)) setOpenedAt(null);
    };
    document.addEventListener("pointerdown", away);
    return () => document.removeEventListener("pointerdown", away);
  }, [open]);

  const close = (refocus: boolean) => {
    setOpenedAt(null);
    if (refocus) button.current?.focus();
  };

  const activate = (n: NotificationRow) => {
    if (isUnread(n)) {
      setReadIds((s) => new Set(s).add(n.id));
      void safeAction(() => markNotificationReadAction(n.id)).then((r) => {
        // hata: iyimser güncellemeyi geri al
        if (!r.ok) setReadIds((s) => { const c = new Set(s); c.delete(n.id); return c; });
      });
    }
    setOpenedAt(null);
  };

  const markAll = () => {
    setAllKey(key);
    start(async () => {
      const r = await safeAction(() => markAllNotificationsReadAction());
      if (!r.ok) setAllKey(null); // hata: "tümü okundu" iyimser durumunu geri al
      router.refresh();
    });
  };

  const label = count > 0 ? plural(lang, count, n10.bellUnread) : n10.bell;

  return (
    <div
      ref={root}
      className="relative"
      onKeyDown={(e) => {
        if (e.key === "Escape" && open) {
          e.stopPropagation();
          close(true);
        }
      }}
      onBlur={(e) => {
        if (open && e.relatedTarget && !root.current?.contains(e.relatedTarget as Node)) setOpenedAt(null);
      }}
    >
      <button
        ref={button}
        type="button"
        aria-label={label}
        aria-expanded={open}
        aria-haspopup="dialog"
        aria-controls={open ? panelId : undefined}
        onClick={() => {
          if (open) return close(false);
          setNow(new Date());
          setOpenedAt(pathname);
        }}
        className={cx(
          "relative flex size-11 items-center justify-center rounded-box text-ink-2 hover:bg-ground hover:text-ink lg:size-9",
          open && "bg-ground text-ink",
        )}
      >
        <Bell aria-hidden className="size-[18px]" strokeWidth={1.75} />
        {count > 0 && (
          <span
            aria-hidden
            className="t-data absolute top-1.5 right-0.5 inline-flex lg:top-0.5 lg:right-0 h-4 min-w-4 items-center justify-center rounded-tag bg-signal-ink px-1 text-[11px] font-bold text-paper"
          >
            {count > 99 ? "99+" : count}
          </span>
        )}
      </button>
      <span role="status" className="sr-only">
        {count > 0 ? label : ""}
      </span>
      {open && (
        <div
          ref={panel}
          id={panelId}
          role="dialog"
          aria-label={n10.panel}
          tabIndex={-1}
          className="fixed inset-x-2 top-[60px] z-40 max-h-[min(560px,calc(100dvh-80px))] overflow-hidden rounded-box border border-line bg-paper shadow-pop focus:outline-none lg:absolute lg:inset-x-auto lg:top-full lg:right-0 lg:mt-2 lg:w-[420px]"
        >
          <div className="flex items-center justify-between gap-3 border-b border-line px-4 py-2.5">
            <h2 className="t-head text-[15px]">{n10.title}</h2>
            <button
              type="button"
              onClick={markAll}
              disabled={count === 0}
              className="-mr-2 flex min-h-11 items-center gap-1.5 rounded-box px-2 py-1 text-[13px] font-semibold text-sea hover:bg-sea-wash lg:min-h-0 disabled:text-ink-3-text disabled:hover:bg-transparent"
            >
              <CheckCheck aria-hidden className="size-4" />
              {n10.markAll}
            </button>
          </div>
          {items.length === 0 ? (
            <p className="px-4 py-6 text-sm text-ink-2">
              <span className="block font-semibold text-ink">{n10.empty}</span>
              {n10.emptyHint}
            </p>
          ) : (
            <ul className="max-h-[min(440px,calc(100dvh-170px))] divide-y divide-line overflow-y-auto">
              {items.map((n) => (
                <li key={n.id}>
                  <NotificationItem
                    view={describeNotification(n, lang, t)}
                    unread={isUnread(n)}
                    unreadLabel={n10.unread}
                    time={now ? relativeTime(lang, n.created_at, now) : ""}
                    onActivate={() => activate(n)}
                  />
                </li>
              ))}
            </ul>
          )}
          <div className="border-t border-line px-4 py-2.5">
            <Link
              href={href}
              onClick={() => setOpenedAt(null)}
              className="-my-2.5 inline-flex min-h-11 items-center text-[13px] font-semibold text-sea hover:underline lg:my-0 lg:min-h-0"
            >
              {n10.viewAll}
            </Link>
          </div>
        </div>
      )}
    </div>
  );
}
