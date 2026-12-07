import { data, getContext } from "@/data";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { BellStatic, NotificationBell } from "./bell";

/** Sunucu sarmalayıcı: oturum açıksa son 10 bildirim + okunmamış sayısı. Suspense içinde kullanılır. */
export async function NotificationBellLive({ lang, t }: { lang: Lang; t: Dict }) {
  const ctx = await getContext().catch(() => null);
  if (!ctx?.profile) return null;
  const page = await data()
    .listNotifications({ limit: 10, offset: 0 })
    .catch(() => null);
  if (!page) return <BellStatic label={t.notif.bell} />;
  return <NotificationBell lang={lang} items={page.rows} unread={page.unread} t={{ notif: t.notif, order: t.order }} href={`/${lang}/notificaciones`} />;
}
