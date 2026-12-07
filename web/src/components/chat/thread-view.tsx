"use client";

import { useCallback, useEffect, useMemo, useRef, useState, useSyncExternalStore, useTransition, type KeyboardEvent } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { FileText, Package, Send, WifiOff, X } from "lucide-react";
import { markReadAction, respondQuoteAction, sendMessageAction } from "@/actions/messages";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { errorText } from "@/i18n/errors";
import { fmt } from "@/i18n/format";
import type { CompanyKind, Message, ProductListRow, QuoteWithItems, RfqBoardRow } from "@/data/types";
import { browserClient } from "@/lib/supabase/browser";
import { Button, buttonClass } from "@/components/ui/button";
import { ChatBubble, SystemNotice } from "@/components/trade/chat-bubble";
import { QuoteCard } from "@/components/trade/quote-card";
import { WithdrawQuote } from "@/components/orders/withdraw-quote";
import { outbox, type OutboxEntry } from "./outbox";
import { safeAction } from "@/lib/safe-action";
import { createBackoff, startLive, whenOnline } from "@/lib/live-channel";

export type ThreadItem = {
  m: Message;
  mine: boolean;
  timeLabel: string;
  /** Gün değiştiyse ayraç metni ("Hoy", "Ayer", "28 nov"). */
  dayLabel: string | null;
  systemText?: string;
};

type Pending = { entry: OutboxEntry; status: "sending" | "queued" | "failed"; error?: string };

export type ThreadText = Pick<Dict, "chat" | "price" | "units" | "states" | "quote" | "common" | "errors" | "seller">;

/** Gönderilen mesajın çevirisini ister (yanıt beklenmez; çeviri Realtime UPDATE ile gelir). */
function requestTranslation(messageId: string) {
  void fetch("/api/translate", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ message_id: messageId }),
    keepalive: true,
  }).catch(() => undefined);
}

/**
 * Sohbet: sunucudan gelen mesajlar + Realtime ile düşen yeni mesajlar/çeviriler + yerel kuyruk.
 * Gönderim iyimserdir (client_id); bağlantı yoksa mesaj yerel kuyrukta bekler ve `online` olayında
 * aynı client_id ile gönderilir (send_message tekrarı güvenli).
 */
export function ThreadView({
  conversationId,
  viewerId,
  viewerLang,
  viewerRole,
  items,
  quotes,
  products,
  rfqs,
  portName,
  saveData,
  attach,
  draft,
  olderHref,
  newerHref,
  t,
}: {
  conversationId: string;
  viewerId: string;
  viewerLang: Lang;
  viewerRole: CompanyKind;
  items: ThreadItem[];
  quotes: Record<string, QuoteWithItems>;
  products: Record<string, ProductListRow>;
  rfqs: Record<string, RfqBoardRow>;
  portName: string;
  saveData: boolean;
  attach: { id: string; title: string } | null;
  /** Yazı alanının başlangıç metni (ör. ürün sayfasındaki "Solicitar muestra") — kullanıcı düzenleyip kendisi gönderir */
  draft?: string;
  /** Daha eski mesaj penceresi (son N mesaj gösterilir) */
  olderHref?: string;
  /** Eski penceredeyken son mesajlara dönüş */
  newerHref?: string;
  t: ThreadText;
}) {
  const router = useRouter();
  const [pending, setPending] = useState<Pending[]>([]);
  const [live, setLive] = useState<Message[]>([]);
  const [patches, setPatches] = useState<Record<string, Message>>({});
  const [text, setText] = useState(draft ?? "");
  const [attached, setAttached] = useState(attach);
  const online = useSyncExternalStore(subscribeOnline, () => navigator.onLine, () => true);
  const endRef = useRef<HTMLDivElement>(null);
  const f = fmt(viewerLang);
  const base = `/${viewerLang}`;

  // Gecikmeli tazeleme (art arda olayları tek router.refresh'te toplar); zamanlayıcı kapanışta tutulur.
  const refreshSoon = useMemo(() => debounce(whenOnline(() => router.refresh()), 250), [router]);

  // ── gönderim ─────────────────────────────────────────────
  // "En cola" kalan mesajlar: Wi-Fi bağlı ama internet yokken `online` olayı gelmez → artan aralıkla
  // (2 s, 4 s … 60 s) kendiliğinden yeniden dener; sekme görünür olunca / odakta ve elle "Reintentar" ile boşaltılır.
  const [backoff] = useState(() => createBackoff());
  const deliver = useCallback(
    async (entry: OutboxEntry) => {
      setPending((xs) => upsert(xs, { entry, status: "sending" }));
      if (typeof navigator !== "undefined" && !navigator.onLine) {
        setPending((xs) => upsert(xs, { entry, status: "queued" }));
        return;
      }
      try {
        const res = await sendMessageAction({
          conversation_id: entry.conversation_id,
          body: entry.body,
          lang: entry.lang,
          client_id: entry.client_id,
          kind: entry.kind,
          product_id: entry.product_id,
        });
        if (res.ok) {
          backoff.reset();
          outbox.remove(entry.client_id);
          setLive((xs) => (xs.some((m) => m.id === res.value.id) ? xs : [...xs, res.value]));
          if (res.value.body) requestTranslation(res.value.id);
          refreshSoon();
        } else {
          // iş kuralı hatası: kuyruktan çıkar, "no enviado" + reintentar
          outbox.remove(entry.client_id);
          setPending((xs) => upsert(xs, { entry, status: "failed", error: res.error }));
        }
      } catch {
        // ağ hatası: kuyrukta kalır, artan aralıkla yeniden denenir
        setPending((xs) => upsert(xs, { entry, status: "queued" }));
        backoff.schedule();
      }
    },
    [refreshSoon, backoff],
  );

  // ── ilk açılış: okundu, kuyruğu boşalt, çevrimiçi/dışı ─────
  useEffect(() => {
    endRef.current?.scrollIntoView({ block: "end" });
    void safeAction(() => markReadAction(conversationId));
    const flush = () => {
      backoff.cancel();
      outbox.list(conversationId).forEach((e) => void deliver(e));
    };
    backoff.setTask(flush);
    flush();
    const onVisible = () => {
      if (document.visibilityState === "visible") flush();
    };
    window.addEventListener("online", flush);
    window.addEventListener("focus", flush);
    document.addEventListener("visibilitychange", onVisible);
    return () => {
      window.removeEventListener("online", flush);
      window.removeEventListener("focus", flush);
      document.removeEventListener("visibilitychange", onVisible);
      backoff.cancel();
    };
  }, [conversationId, deliver, backoff]);

  // ── Realtime: yeni mesaj ve çeviri güncellemeleri ─────────
  // Mesajlar ve teklifler AYRI kanalda: bir tablonun aboneliği reddedilirse (ör. `quotes` yayında değilse)
  // sunucu bütün kanalı reddeder; mesaj dinleyicileri bundan etkilenmesin. Ret/zaman aşımında yeniden denenir,
  // yeniden katılınca ve `online`'da kaçan olaylar için sayfa tazelenir (lib/live-channel.ts).
  useEffect(() => {
    const sb = browserClient();
    const catchUp = () => {
      refreshSoon();
      void safeAction(() => markReadAction(conversationId));
    };
    const stopMessages = startLive({
      name: `thread-${conversationId}`,
      open: (topic, onStatus) =>
        sb
          .channel(topic)
          .on(
            "postgres_changes",
            { event: "INSERT", schema: "public", table: "messages", filter: `conversation_id=eq.${conversationId}` },
            (p) => {
              const m = p.new as Message;
              setLive((xs) => (xs.some((x) => x.id === m.id) ? xs : [...xs, { ...m, translations: m.translations ?? {} }]));
              if (m.sender_id !== viewerId) void safeAction(() => markReadAction(conversationId));
              // teklif/ürün/sistem mesajı: gömülü veri için sunucudan tazele
              if (m.kind !== "text" || m.quote_id || m.product_id || m.rfq_id) refreshSoon();
            },
          )
          .on(
            "postgres_changes",
            { event: "UPDATE", schema: "public", table: "messages", filter: `conversation_id=eq.${conversationId}` },
            (p) => {
              const m = p.new as Message;
              setPatches((xs) => ({ ...xs, [m.id]: { ...m, translations: m.translations ?? {} } }));
            },
          )
          .subscribe((s) => onStatus(s)),
      close: (ch) => void sb.removeChannel(ch),
      onCatchUp: catchUp,
    });
    const stopQuotes = startLive({
      name: `thread-quotes-${conversationId}`,
      open: (topic, onStatus) =>
        sb
          .channel(topic)
          .on(
            "postgres_changes",
            { event: "UPDATE", schema: "public", table: "quotes", filter: `conversation_id=eq.${conversationId}` },
            () => refreshSoon(),
          )
          .subscribe((s) => onStatus(s)),
      close: (ch) => void sb.removeChannel(ch),
      onCatchUp: refreshSoon,
    });
    return () => {
      stopMessages();
      stopQuotes();
    };
  }, [conversationId, viewerId, refreshSoon]);

  // ── görünüm listesi ────────────────────────────────────────
  const merged = useMemo(() => {
    const known = new Set(items.map((i) => i.m.id));
    const fromLive: ThreadItem[] = live
      .filter((m) => !known.has(m.id))
      .map((m) => ({ m, mine: m.sender_id === viewerId, timeLabel: f.time(m.created_at), dayLabel: null }));
    const all = [...items, ...fromLive].map((it) => (patches[it.m.id] ? { ...it, m: { ...it.m, translations: patches[it.m.id].translations } } : it));
    const sent = new Set(all.map((i) => i.m.client_id));
    return { all, pending: pending.filter((p) => !sent.has(p.entry.client_id)) };
  }, [items, live, patches, pending, viewerId, f]);

  useEffect(() => {
    endRef.current?.scrollIntoView({ block: "end", behavior: "smooth" });
  }, [merged.all.length, merged.pending.length]);

  function submit() {
    const body = text.trim();
    if (!body && !attached) return;
    const entry: OutboxEntry = {
      conversation_id: conversationId,
      client_id: crypto.randomUUID(),
      body,
      lang: viewerLang,
      kind: attached ? "product" : "text",
      product_id: attached?.id ?? null,
      created_at: new Date().toISOString(),
    };
    outbox.add(entry);
    setText("");
    setAttached(null);
    void deliver(entry);
  }

  function onKey(e: KeyboardEvent<HTMLTextAreaElement>) {
    if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
      e.preventDefault();
      submit();
    }
  }

  const bubble = (m: Message, mine: boolean, timeLabel: string, status?: Pending["status"] | "sent", onRetry?: () => void, error?: string) => (
    <ChatBubble
      message={m}
      mine={mine}
      viewerLang={viewerLang}
      timeLabel={timeLabel}
      status={status === "queued" ? "queued" : status}
      statusNote={error ? errorText(t.errors, error) : undefined}
      onRetry={onRetry}
      product={m.product_id ? products[m.product_id] : undefined}
      productHref={m.product_id && products[m.product_id] ? `${base}/producto/${products[m.product_id].slug}` : undefined}
      portName={portName}
      rfq={m.rfq_id ? rfqs[m.rfq_id] : undefined}
      saveData={saveData}
      t={t}
    />
  );

  return (
    <div className="flex min-h-0 flex-1 flex-col">
      {!online && (
        <p role="status" className="flex items-center gap-2 border-b border-line bg-tag/30 px-4 py-1.5 text-xs font-medium">
          <WifiOff aria-hidden className="size-3.5" />
          {t.chat.offline}
        </p>
      )}
      <div
        role="log"
        aria-label={t.chat.messagesLabel}
        aria-live="polite"
        className="flex flex-col gap-2 px-3 py-4 sm:px-5 lg:min-h-0 lg:flex-1 lg:overflow-y-auto"
      >
        {olderHref && (
          <Link href={olderHref} className={`${buttonClass({ variant: "quiet", size: "sm" })} self-center`}>
            {t.chat.older}
          </Link>
        )}
        {newerHref && (
          <p role="status" className="t-data text-center text-xs text-ink-2">
            {t.chat.olderNote}
          </p>
        )}
        {merged.all.map((it) => (
          <div key={it.m.id} className="flex flex-col gap-2">
            {it.dayLabel && (
              <p className="t-data my-2 text-center text-xs font-semibold text-ink-3-text">
                <span className="rounded-tag bg-ground px-2 py-0.5">{it.dayLabel}</span>
              </p>
            )}
            {it.m.kind === "system" ? (
              <SystemNotice text={it.systemText ?? t.chat.kinds.system} timeLabel={it.timeLabel} iso={it.m.created_at} />
            ) : it.m.kind === "quote" && it.m.quote_id && quotes[it.m.quote_id] ? (
              <div className={it.mine ? "flex justify-end" : "flex justify-start"}>
                <QuoteCard
                  quote={quotes[it.m.quote_id]}
                  viewerRole={viewerRole}
                  lang={viewerLang}
                  t={t.quote}
                  units={t.units}
                  days_t={t.common.days}
                  orderHref={quotes[it.m.quote_id].order_number ? `${base}/pedidos/${quotes[it.m.quote_id].order_number}` : `${base}/pedidos`}
                  className="max-w-[620px]"
                  actions={
                    quotes[it.m.quote_id].status === "sent" && viewerRole === "buyer" ? (
                      <QuoteActions quoteId={it.m.quote_id} t={t} onDone={refreshSoon} />
                    ) : quotes[it.m.quote_id].status === "sent" && viewerRole === "supplier" ? (
                      <WithdrawQuote quoteId={it.m.quote_id} t={t} onDone={refreshSoon} />
                    ) : (
                      <time dateTime={it.m.created_at} className="t-data text-xs text-ink-3-text">
                        {it.timeLabel}
                      </time>
                    )
                  }
                />
              </div>
            ) : (
              bubble(it.m, it.mine, it.timeLabel)
            )}
          </div>
        ))}
        {merged.pending.map((p) => (
          <div key={p.entry.client_id}>
            {bubble(
              pendingMessage(p.entry),
              true,
              f.time(p.entry.created_at),
              p.status,
              () => {
                // elle yeniden dene (kuyrukta ya da gönderilemedi); başarıda artan aralık sayacı sıfırlanır
                outbox.add(p.entry);
                void deliver(p.entry);
              },
              p.error,
            )}
          </div>
        ))}
        {newerHref && (
          <Link href={newerHref} className={`${buttonClass({ variant: "secondary", size: "sm" })} self-center`}>
            {t.chat.newer}
          </Link>
        )}
        <div ref={endRef} />
      </div>

      <form
        onSubmit={(e) => {
          e.preventDefault();
          submit();
        }}
        className="sticky bottom-14 z-10 border-t border-line bg-paper px-3 py-2.5 sm:px-5 lg:static"
      >
        {attached && (
          <p className="mb-2 flex items-center gap-2 rounded-tag border border-line bg-ground px-2 py-1 text-sm">
            <Package aria-hidden className="size-4 shrink-0 text-ink-2" />
            <span className="t-narrow shrink-0 text-xs text-ink-3-text">{t.chat.productRef}</span>
            <span className="truncate">{attached.title}</span>
            <button
              type="button"
              onClick={() => setAttached(null)}
              aria-label={t.common.close}
              className="-my-3 -mr-2 ml-auto flex size-11 shrink-0 items-center justify-center rounded-tag text-ink-2 hover:bg-line lg:my-0 lg:mr-0 lg:size-6"
            >
              <X aria-hidden className="size-4" />
            </button>
          </p>
        )}
        <div className="flex items-end gap-2">
          {viewerRole === "supplier" && (
            // Teklif oluşturma formu sonraki dalgada: /[lang]/mensajes/[id]/cotizar (CONVENTIONS.md → bağlantı noktaları)
            <Link
              href={`${base}/mensajes/${conversationId}/cotizar`}
              title={t.seller.sendQuoteHint}
              className={`${buttonClass({ variant: "secondary" })} px-3`}
            >
              <FileText aria-hidden className="size-4" />
              <span className="max-sm:sr-only">{t.seller.sendQuote}</span>
            </Link>
          )}
          <label htmlFor="composer" className="sr-only">
            {t.chat.placeholder}
          </label>
          <textarea
            id="composer"
            rows={1}
            value={text}
            onChange={(e) => setText(e.target.value)}
            onKeyDown={onKey}
            placeholder={t.chat.placeholder}
            aria-describedby="composer-hint"
            maxLength={4000}
            className="max-h-40 min-h-11 flex-1 resize-none rounded-box border border-line bg-paper px-3 py-2.5 text-[16px] leading-[22px] [field-sizing:content] placeholder:text-ink-3-text hover:border-ink-3 field-focus lg:min-h-10 lg:py-2 lg:text-[15px]"
          />
          <Button type="submit" disabled={!text.trim() && !attached} aria-label={t.chat.send} className="px-3 sm:px-4">
            <Send aria-hidden className="size-4" />
            <span className="max-sm:sr-only">{t.chat.send}</span>
          </Button>
        </div>
        <p id="composer-hint" className="t-data mt-1 hidden text-xs text-ink-3-text sm:block">
          {t.chat.hint}
        </p>
      </form>
    </div>
  );
}

function subscribeOnline(cb: () => void) {
  window.addEventListener("online", cb);
  window.addEventListener("offline", cb);
  return () => {
    window.removeEventListener("online", cb);
    window.removeEventListener("offline", cb);
  };
}

/** Art arda çağrıları tek çağrıda toplar. */
function debounce(fn: () => void, ms: number) {
  let timer: ReturnType<typeof setTimeout> | null = null;
  return () => {
    if (timer) clearTimeout(timer);
    timer = setTimeout(fn, ms);
  };
}

function upsert(xs: Pending[], p: Pending) {
  const i = xs.findIndex((x) => x.entry.client_id === p.entry.client_id);
  if (i < 0) return [...xs, p];
  const copy = xs.slice();
  copy[i] = p;
  return copy;
}

function pendingMessage(e: OutboxEntry): Message {
  return {
    id: `local-${e.client_id}`,
    conversation_id: e.conversation_id,
    sender_id: null,
    kind: e.kind,
    body: e.body,
    lang: e.lang,
    translations: {},
    attachment_path: null,
    attachment_meta: null,
    product_id: e.product_id,
    rfq_id: null,
    quote_id: null,
    system_event: null,
    client_id: e.client_id,
    created_at: e.created_at,
  };
}

function QuoteActions({ quoteId, t, onDone }: { quoteId: string; t: ThreadText; onDone: () => void }) {
  const [pending, start] = useTransition();
  const [error, setError] = useState<string | null>(null);
  const respond = (accept: boolean) =>
    start(async () => {
      const res = await safeAction(() => respondQuoteAction(quoteId, accept));
      if (res.ok) {
        setError(null);
        onDone();
      } else setError(res.error);
    });
  return (
    <div className="flex w-full flex-col gap-2 sm:w-auto sm:items-end">
      <div className="flex gap-2">
        <Button variant="quiet" size="sm" disabled={pending} onClick={() => respond(false)}>
          {t.quote.decline}
        </Button>
        <Button size="sm" busy={pending} disabled={pending} onClick={() => respond(true)}>
          {pending ? t.quote.working : t.quote.accept}
        </Button>
      </div>
      {error ? (
        <p role="alert" className="text-xs text-signal-ink">
          {errorText(t.errors, error)}
        </p>
      ) : (
        <p className="text-xs text-ink-3-text">{t.quote.acceptHint}</p>
      )}
    </div>
  );
}
