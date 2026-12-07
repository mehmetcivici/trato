"use client";

import { useState } from "react";
import Link from "next/link";
import { Languages } from "lucide-react";
import type { Lang } from "@/i18n/config";
import type { Dict } from "@/i18n/dict/es";
import { l10n } from "@/i18n/l10n";
import { qtyShort, unitShort } from "@/i18n/labels";
import type { Message, ProductListRow, RfqBoardRow } from "@/data/types";
import { cx } from "@/lib/cx";
import { PriceTag } from "./price-tag";
import { ProductImage } from "./product-image";
import { rfqText } from "./rfq-row";

export type ChatText = Pick<Dict, "chat" | "price" | "units" | "states">;

/**
 * Sohbet balonu. Karşı tarafın mesajı, izleyicinin dilinde çevirisi varsa çeviriyle açılır;
 * "Ver original" ile orijinal görülür. Çeviri yoksa yalnız orijinal gösterilir, geçiş düğmesi çıkmaz.
 * Kendi mesajında çeviri varsa karşı tarafın gördüğü metin "Ver traducción" ile açılabilir.
 * Geçiş düğmelerinin adı duruma göre değiştiği için aria-pressed kullanılmaz (ad + basılı durumu çelişirdi).
 */
export function ChatBubble({
  message,
  mine,
  viewerLang,
  timeLabel,
  status = "sent",
  statusNote,
  onRetry,
  product,
  productHref,
  portName,
  rfq,
  saveData,
  t,
}: {
  message: Message;
  mine: boolean;
  viewerLang: Lang;
  timeLabel: string;
  status?: "sent" | "sending" | "queued" | "failed";
  /** Başarısız gönderimde hata metni (errorText). */
  statusNote?: string;
  onRetry?: () => void;
  product?: ProductListRow;
  productHref?: string;
  portName?: string;
  rfq?: RfqBoardRow;
  saveData?: boolean;
  t: ChatText;
}) {
  const src = (message.lang ?? viewerLang) as Lang;
  const translation = !mine && src !== viewerLang ? message.translations[viewerLang] : undefined;
  const ownTranslation = mine ? Object.entries(message.translations).find(([k, v]) => k !== src && v)?.[1] : undefined;
  const [showOriginal, setShowOriginal] = useState(false);
  const [showOwnTranslation, setShowOwnTranslation] = useState(false);

  const body = translation && !showOriginal ? translation : mine && showOwnTranslation && ownTranslation ? ownTranslation : message.body;

  return (
    <div className={cx("flex", mine ? "justify-end" : "justify-start")}>
      <div
        className={cx(
          "max-w-[min(85%,560px)] min-w-0 rounded-box border px-3 py-2",
          mine ? "border-sea/25 bg-sea-wash" : "border-line bg-paper",
          status === "failed" && "border-signal",
          status === "queued" && "border-dashed",
        )}
      >
        {product && (
          <Link
            href={productHref ?? "#"}
            className="mb-2 flex gap-3 rounded-tag border border-line bg-paper p-2 hover:border-ink-3"
          >
            <ProductImage
              path={product.image_path}
              alt=""
              title={l10n(product.title, viewerLang)}
              saveData={saveData}
              noImageLabel={t.states.noImage}
              className="size-16 shrink-0 rounded-tag text-[11px] [&>span]:text-[11px] [&>span]:leading-[13px]"
            />
            <span className="flex min-w-0 flex-col gap-1">
              <span className="t-narrow text-xs text-ink-3-text">{t.chat.productRef}</span>
              <span className="line-clamp-2 text-sm leading-[18px] font-medium">{l10n(product.title, viewerLang)}</span>
              <PriceTag
                fob={product.price_moq_usd}
                unitShort={unitShort(t.units, product.unit)}
                landed={product.landed_unit_usd}
                portName={portName ?? product.dest_port}
                t={t.price}
                lang={viewerLang}
                size="sm"
              />
            </span>
          </Link>
        )}
        {rfq && (
          <div className="mb-2 rounded-tag border border-line bg-ground px-2 py-1.5">
            <p className="t-narrow text-xs text-ink-3-text">{t.chat.rfqRef}</p>
            <p className="text-sm font-medium">{rfqText(rfq, viewerLang).title}</p>
            <p className="t-data text-xs text-ink-2">
              {qtyShort(viewerLang, t.units, rfq.unit, rfq.qty)} → {rfq.dest_port}
            </p>
          </div>
        )}
        {body && (
          <p lang={body === message.body ? (message.lang ?? undefined) : viewerLang} className="text-[15px] leading-[21px] break-words whitespace-pre-wrap">
            {body}
          </p>
        )}
        <div className="t-data mt-1 flex flex-wrap items-center justify-end gap-x-3 gap-y-0.5 text-xs text-ink-3-text">
          {translation && (
            <span className="mr-auto inline-flex items-center gap-1">
              <Languages aria-hidden className="size-3.5" />
              <span>{showOriginal ? t.chat.originalIn[src] : t.chat.translatedFrom[src]}</span>
              <span aria-hidden>·</span>
              <button
                type="button"
                onClick={() => setShowOriginal((v) => !v)}
                className="-my-[14px] py-[14px] font-semibold text-sea underline-offset-2 hover:underline lg:my-0 lg:py-0"
              >
                {showOriginal ? t.chat.showTranslation : t.chat.showOriginal}
              </button>
            </span>
          )}
          {ownTranslation && (
            <button
              type="button"
              onClick={() => setShowOwnTranslation((v) => !v)}
              className="-my-[14px] mr-auto inline-flex items-center gap-1 py-[14px] font-semibold text-sea underline-offset-2 hover:underline lg:my-0 lg:py-0"
            >
              <Languages aria-hidden className="size-3.5" />
              {showOwnTranslation ? t.chat.showOriginal : t.chat.showTranslation}
            </button>
          )}
          {status === "sending" && <span>{t.chat.sending}</span>}
          {status === "queued" && (
            <span className="font-semibold text-ink-2">
              {t.chat.queued}
              {onRetry && <RetryLink onRetry={onRetry} label={t.chat.retry} />}
            </span>
          )}
          {status === "failed" && (
            <span className="text-signal-ink">
              {t.chat.failed}
              {statusNote && <> · {statusNote}</>}
              {onRetry && <RetryLink onRetry={onRetry} label={t.chat.retry} />}
            </span>
          )}
          <time dateTime={message.created_at}>{timeLabel}</time>
        </div>
      </div>
    </div>
  );
}

/** Balon alt satırındaki "Reintentar" (kuyrukta ve gönderilemedi durumları). */
function RetryLink({ onRetry, label }: { onRetry: () => void; label: string }) {
  return (
    <>
      {" · "}
      <button type="button" onClick={onRetry} className="font-semibold underline underline-offset-2">
        {label}
      </button>
    </>
  );
}

/** Sistem mesajı: ortada, iki yanı çizgili tek satır. */
export function SystemNotice({ text, timeLabel, iso }: { text: string; timeLabel: string; iso: string }) {
  return (
    <p className="t-data my-1 flex items-center gap-3 text-xs text-ink-2">
      <span aria-hidden className="h-px flex-1 bg-line" />
      <span className="max-w-[80%] text-center">
        {text} · <time dateTime={iso}>{timeLabel}</time>
      </span>
      <span aria-hidden className="h-px flex-1 bg-line" />
    </p>
  );
}
