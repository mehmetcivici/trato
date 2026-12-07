import { Suspense } from "react";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { data, getContext } from "@/data";
import type { Lang } from "@/i18n/config";
import { getDict, getLang, type Dict } from "@/i18n";
import { dayKey, daysBetween, fmt } from "@/i18n/format";
import { locales } from "@/i18n/config";
import { fill, l10n } from "@/i18n/l10n";
import { responseTime } from "@/i18n/labels";
import { getDestPort, getSaveData } from "@/lib/request";
import { EmptyState, Loading, Skeleton } from "@/components/ui/states";
import { VerificationMark } from "@/components/trade/supplier-badge";
import { systemText } from "@/components/trade/system-text";
import { portOf } from "@/lib/ports";
import { ThreadView, type ThreadItem } from "@/components/chat/thread-view";

export default async function ThreadPage({ params, searchParams }: PageProps<"/[lang]/mensajes/[id]">) {
  const lang = await getLang();
  const t = getDict(lang);
  return (
    <Suspense fallback={<ThreadSkeleton t={t} />}>
      <Thread lang={lang} t={t} params={params} searchParams={searchParams} />
    </Suspense>
  );
}

async function Thread({
  lang,
  t,
  params,
  searchParams,
}: {
  lang: Lang;
  t: Dict;
  params: PageProps<"/[lang]/mensajes/[id]">["params"];
  searchParams: PageProps<"/[lang]/mensajes/[id]">["searchParams"];
}) {
  const [{ id }, sp] = await Promise.all([params, searchParams]);
  const db = data();
  const dest = await getDestPort();
  // ?antes=<ISO>: o andan önceki mesaj penceresi ("Ver mensajes anteriores"); geçersizse yok sayılır
  // (ham değer korunur: mikro saniye hassasiyeti; yalnız zaman damgası biçimi kabul edilir)
  const before =
    typeof sp.antes === "string" && /^\d{4}-\d{2}-\d{2}T[\d:.]+(Z|[+-]\d{2}(:?\d{2})?)?$/.test(sp.antes) && !Number.isNaN(Date.parse(sp.antes))
      ? sp.antes
      : undefined;
  // Geçersiz kimlik (ör. /mensajes/abc): sorgu 22P02 ile hata sınırına düşmesin → "bulunamadı"
  const validId = /^[0-9a-f-]{36}$/i.test(id);
  const [thread, saveData, ports, ctx] = await Promise.all([
    validId ? db.getConversation(id, dest, { before }) : Promise.resolve(null),
    getSaveData(),
    db.listPorts(),
    getContext(),
  ]);
  const back = (
    <Link href={`/${lang}/mensajes`} className="-my-[13px] inline-flex items-center gap-1 py-[13px] text-sm font-semibold text-sea lg:my-0 lg:py-0 lg:hidden">
      <ArrowLeft aria-hidden className="size-4" />
      {t.chat.list}
    </Link>
  );
  if (!thread) {
    return (
      <div className="p-4">
        {back}
        <EmptyState className="mt-3" titleAs="h1" title={t.chat.notFound} />
      </div>
    );
  }
  const now = new Date();
  const f = fmt(lang);
  const viewerKind = thread.viewer_role;
  const orderNumberFor = (quoteId: string | null) => (quoteId && thread.quotes[quoteId]?.order_number) || null;

  // Gün başlıkları görüntüleyenin saat diliminde (etiket ve gruplama aynı takvimden; UTC değil)
  const tz = locales[lang].timeZone;
  const items: ThreadItem[] = thread.messages.map((m, i, all) => {
    const day = dayKey(m.created_at, tz);
    const diff = daysBetween(m.created_at, now, tz);
    const newDay = i === 0 || dayKey(all[i - 1].created_at, tz) !== day;
    const dayLabel = newDay ? (diff <= 0 ? t.chat.today : diff === 1 ? t.chat.yesterday : f.date(m.created_at)) : null;
    const mine = m.sender_id != null && m.sender_id === ctx.profile?.id;
    return {
      m,
      mine,
      timeLabel: f.time(m.created_at),
      dayLabel,
      systemText: m.kind === "system" ? systemText(m, t.chat, t.order.status, orderNumberFor(m.quote_id)) : undefined,
    };
  });

  const attachId = typeof sp.producto === "string" ? sp.producto : null;
  // yalnız iliştirilen ürün (ilk 100 ürünle sınırlı değil); başka tedarikçinin ürünü iliştirilmez
  const attachRow =
    attachId && /^[0-9a-f-]{36}$/i.test(attachId)
      ? (await db.listProducts({ dest_port: dest, ids: [attachId], limit: 1 })).filter((p) => p.company_id === thread.counterpart.id)
      : [];
  const attachProduct = attachRow.find((p) => p.id === attachId);
  const c = thread.counterpart;
  const rt = responseTime(t.supplier, c.avg_response_minutes);

  return (
    <div className="flex min-h-0 flex-col bg-ground lg:h-full">
      <header className="sticky top-14 z-20 border-b border-line bg-paper px-3 py-2.5 sm:px-5 lg:static">
        {back}
        <div className="flex flex-wrap items-center gap-x-3 gap-y-0.5">
          <h1 className="t-head min-w-0 truncate text-[17px] leading-6" title={c.name}>
            {c.name}
          </h1>
          <VerificationMark status={c.verification} t={t.supplier} />
        </div>
        <p className="t-data text-xs text-ink-2">
          {[c.city, c.region].filter((x, i, a) => x && a.indexOf(x) === i).join(", ")}
          {rt && <span className="text-ink-3-text"> · {rt}</span>}
        </p>
      </header>
      <ThreadView
        conversationId={thread.conversation.id}
        viewerId={ctx.profile?.id ?? ""}
        viewerLang={lang}
        viewerRole={viewerKind}
        items={items}
        quotes={thread.quotes}
        products={thread.products}
        rfqs={thread.rfqs}
        portName={portOf(ports, dest).name}
        saveData={saveData}
        attach={attachProduct ? { id: attachProduct.id, title: l10n(attachProduct.title, lang) } : null}
        draft={attachProduct && sp.muestra === "1" ? fill(t.chat.sampleDraft, { product: l10n(attachProduct.title, lang) }) : undefined}
        olderHref={
          thread.has_older && thread.messages[0]
            ? `/${lang}/mensajes/${thread.conversation.id}?antes=${encodeURIComponent(thread.messages[0].created_at)}`
            : undefined
        }
        newerHref={before ? `/${lang}/mensajes/${thread.conversation.id}` : undefined}
        t={{ chat: t.chat, price: t.price, units: t.units, states: t.states, quote: t.quote, common: t.common, errors: t.errors, seller: t.seller }}
      />
    </div>
  );
}

function ThreadSkeleton({ t }: { t: Dict }) {
  return (
    <Loading label={t.common.loading} className="flex flex-col gap-3 p-5">
      <Skeleton className="h-6 w-1/3" />
      <Skeleton className="h-16 w-2/3" />
      <Skeleton className="ml-auto h-12 w-1/2" />
      <Skeleton className="h-40 w-3/4" />
    </Loading>
  );
}

