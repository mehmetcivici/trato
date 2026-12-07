"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { CheckCheck } from "lucide-react";
import { markAllNotificationsReadAction, markNotificationReadAction } from "@/actions/notifications";
import type { NotificationRow } from "@/data/account-types";
import type { Lang } from "@/i18n/config";
import { fmt } from "@/i18n/format";
import { plural } from "@/i18n/l10n";
import { describeNotification, type NotifText } from "./describe";
import { NotificationItem } from "./item";
import { safeAction } from "@/lib/safe-action";

/** Tam sayfa bildirim listesi: tıklayınca okundu (iyimser), "tümünü okundu yap". */
export function NotificationList({
  lang,
  items,
  unread,
  t,
}: {
  lang: Lang;
  items: NotificationRow[];
  unread: number;
  t: NotifText;
}) {
  const router = useRouter();
  const [readIds, setReadIds] = useState<ReadonlySet<string>>(new Set());
  const [allKey, setAllKey] = useState<string | null>(null);
  const [, start] = useTransition();
  const key = `${unread}:${items.map((i) => i.id + (i.read_at ? "r" : "u")).join(",")}`;
  const allRead = allKey === key;
  const f = fmt(lang);
  const isUnread = (n: NotificationRow) => !n.read_at && !allRead && !readIds.has(n.id);
  const count = allRead ? 0 : Math.max(0, unread - items.filter((n) => !n.read_at && readIds.has(n.id)).length);

  return (
    <div>
      <div className="flex min-h-11 flex-wrap items-center justify-between gap-3">
        <p className="t-data text-sm text-ink-2" aria-live="polite">
          {count > 0 ? plural(lang, count, { one: `{n} ${t.notif.unread.toLocaleLowerCase(lang)}`, other: `{n} ${t.notif.unread.toLocaleLowerCase(lang)}` }) : ""}
        </p>
        <button
          type="button"
          disabled={count === 0}
          onClick={() => {
            setAllKey(key);
            start(async () => {
              const r = await safeAction(() => markAllNotificationsReadAction());
              if (!r.ok) setAllKey(null); // hata: "tümü okundu" iyimser durumunu geri al
              router.refresh();
            });
          }}
          className="flex h-11 items-center gap-1.5 rounded-box border border-line bg-paper px-3 text-sm font-semibold text-sea hover:border-sea disabled:text-ink-3-text disabled:hover:border-line lg:h-9"
        >
          <CheckCheck aria-hidden className="size-4" />
          {t.notif.markAll}
        </button>
      </div>
      <ul className="mt-3 divide-y divide-line overflow-hidden rounded-box border border-line bg-paper">
        {items.map((n) => (
          <li key={n.id}>
            <NotificationItem
              view={describeNotification(n, lang, t)}
              unread={isUnread(n)}
              unreadLabel={t.notif.unread}
              time={`${f.dateShort(n.created_at)} · ${f.time(n.created_at)}`}
              onActivate={() => {
                if (!isUnread(n)) return;
                setReadIds((s) => new Set(s).add(n.id));
                void safeAction(() => markNotificationReadAction(n.id)).then((r) => {
                  // hata: iyimser güncellemeyi geri al
                  if (!r.ok) setReadIds((s) => { const c = new Set(s); c.delete(n.id); return c; });
                });
              }}
            />
          </li>
        ))}
      </ul>
    </div>
  );
}
