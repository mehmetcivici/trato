import { cache, Suspense } from "react";
import { data } from "@/data";
import { locales, type Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { daysBetween, fmt } from "@/i18n/format";
import { plural } from "@/i18n/l10n";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { ConversationList, ConversationListLinks, type ConversationListEntry } from "./conversation-list";

/** Liste/sohbet zaman etiketi: bugün → saat, dün → "Ayer", bu hafta → gün, değilse tarih. */
export function whenLabel(lang: Lang, t: Dict["chat"], iso: string, now: Date) {
  const f = fmt(lang);
  const d = daysBetween(iso, now, locales[lang].timeZone); // görüntüleyenin takvim günü (saat etiketiyle aynı dilim)
  if (d <= 0) return f.time(iso);
  if (d === 1) return t.yesterday;
  if (d < 7) return f.weekday(iso);
  return f.dateShort(iso);
}

/** /mensajes'te liste iki kez çiziliyor (masaüstü yan sütun + mobil sayfa): istek başına tek sorgu. */
const listConversationsOnce = cache(() => data().listConversations());

async function Entries({ lang, t, withActive }: { lang: Lang; t: Dict; withActive: boolean }) {
  const list = await listConversationsOnce();
  const now = new Date();
  if (list.length === 0) return <EmptyState className="m-4" title={t.chat.empty} text={t.chat.emptyHint} />;
  const items: ConversationListEntry[] = list.map(({ conversation: c, counterpart, unread }) => ({
    id: c.id,
    name: counterpart.name,
    place: [counterpart.city, counterpart.region].filter((x, i, a) => x && a.indexOf(x) === i).join(", "),
    verified: counterpart.verification === "verified",
    verifiedLabel: t.supplier.verification.verified,
    preview: c.last_message_translations?.[lang] || c.last_message_preview || "",
    previewLang: null,
    kindLabel: c.last_message_kind && c.last_message_kind !== "text" ? t.chat.kinds[c.last_message_kind] : null,
    time: c.last_message_at ? whenLabel(lang, t.chat, c.last_message_at, now) : "",
    iso: c.last_message_at ?? c.created_at,
    unread,
    unreadLabel: plural(lang, unread, t.chat.unread),
  }));
  const base = `/${lang}/mensajes`;
  return withActive ? (
    <Suspense fallback={<ConversationListLinks items={items} base={base} label={t.chat.list} />}>
      <ConversationList items={items} base={base} label={t.chat.list} />
    </Suspense>
  ) : (
    <ConversationListLinks items={items} base={base} label={t.chat.list} />
  );
}

/**
 * `titleAs`: masaüstü yan sütunda (sohbet açıkken sayfanın h1'i karşı tarafın adı) h2; mobil liste sayfasında h1.
 */
export function Conversations({
  lang,
  t,
  withActive = true,
  titleAs: Title = "h1",
}: {
  lang: Lang;
  t: Dict;
  withActive?: boolean;
  titleAs?: "h1" | "h2";
}) {
  const hid = Title === "h1" ? "h-conv" : "h-conv-side";
  return (
    <section aria-labelledby={hid}>
      <Title id={hid} className="t-head sticky top-0 z-10 border-b border-line bg-paper px-4 py-3 text-lg">
        {t.chat.title}
      </Title>
      <Suspense
        fallback={
          <Loading label={t.common.loading} className="space-y-4 p-4">
            {Array.from({ length: 5 }, (_, i) => (
              <div key={i} className="space-y-1.5">
                <Skeleton className="h-4 w-2/3" />
                <Skeleton className="h-3 w-full" />
              </div>
            ))}
          </Loading>
        }
      >
        <Entries lang={lang} t={t} withActive={withActive} />
      </Suspense>
    </section>
  );
}
