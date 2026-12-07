"use client";

/* eslint-disable @next/next/no-img-element -- yüklenen görseller zaten küçültülmüş (BRIEF §2.2) */
import { useRef, useState } from "react";
import { ChevronLeft, ChevronRight, ImagePlus, X } from "lucide-react";
import type { Dict } from "@/i18n/dict/es";
import { fill } from "@/i18n/l10n";
import { publicUrl } from "@/data/storage";
import { browserClient } from "@/lib/supabase/browser";
import { cx } from "@/lib/cx";
import { resizeForUpload } from "./image-resize";

export type ImageItem = {
  key: string;
  /** Depodaki tam boy yol (yükleme bitince) */
  path: string | null;
  /** Önizleme: yerel nesne URL'si ya da depo küçük sürümü */
  preview: string;
  status: "resizing" | "uploading" | "done" | "error";
  /** Bu oturumda yüklendi (kaydedilmeden kaldırılırsa depodan silinir) */
  fresh?: boolean;
  info?: string;
  error?: string;
};

const ACCEPT = ["image/jpeg", "image/png", "image/webp"];

export const itemFromPath = (path: string): ImageItem => ({
  key: path,
  path,
  preview: publicUrl("catalog", path, { thumb: true }),
  status: "done",
});

/**
 * Ürün görselleri: çoklu seçim / sürükle-bırak yükleme (tarayıcıda iki boyuta küçültülür →
 * `catalog/<company_id>/…`), sürükleyerek ya da düğmelerle sıralama, kaldırma. Satırlar
 * (`product_images`) form kaydında yazılır; burada yalnız depo yüklemesi yapılır.
 */
export function ImageManager({
  companyId,
  items,
  onChange,
  max,
  t,
  invalid,
}: {
  companyId: string;
  items: ImageItem[];
  onChange: (next: ImageItem[] | ((prev: ImageItem[]) => ImageItem[])) => void;
  max: number;
  t: Dict["sellerForm"]["images"];
  invalid?: boolean;
}) {
  const input = useRef<HTMLInputElement>(null);
  const [drag, setDrag] = useState<number | null>(null);
  const [over, setOver] = useState(false);
  const [notes, setNotes] = useState<string[]>([]);

  const patch = (key: string, p: Partial<ImageItem>) => onChange((prev) => prev.map((x) => (x.key === key ? { ...x, ...p } : x)));

  async function add(files: File[]) {
    const msgs: string[] = [];
    const ok = files.filter((f) => {
      if (ACCEPT.includes(f.type)) return true;
      msgs.push(fill(t.unsupported, { name: f.name }));
      return false;
    });
    const room = Math.max(0, max - items.length);
    if (ok.length > room) msgs.push(fill(t.tooMany, { n: max }));
    setNotes(msgs);
    const batch = ok.slice(0, room).map((file) => ({ file, key: `new-${crypto.randomUUID()}` }));
    if (!batch.length) return;
    onChange((prev) => [
      ...prev,
      ...batch.map(({ file, key }) => ({ key, path: null, preview: URL.createObjectURL(file), status: "resizing" as const, fresh: true })),
    ]);
    const sb = browserClient();
    // Sırayla: yavaş bağlantıda paralel yükleme hepsini birden yavaşlatır.
    for (const { file, key } of batch) {
      try {
        const { full, thumb } = await resizeForUpload(file);
        patch(key, {
          status: "uploading",
          info: `${fill(t.sizes, { w: full.width, h: full.height, kb: Math.round(full.blob.size / 1024) })} / ${fill(t.sizes, {
            w: thumb.width,
            h: thumb.height,
            kb: Math.round(thumb.blob.size / 1024),
          })}`,
        });
        const name = `${companyId}/p-${Date.now().toString(36)}-${crypto.randomUUID().slice(0, 8)}`;
        const up = (p: string, b: Blob) => sb.storage.from("catalog").upload(p, b, { contentType: "image/jpeg", cacheControl: "31536000", upsert: false });
        const r1 = await up(`${name}.jpg`, full.blob);
        if (r1.error) throw r1.error;
        const r2 = await up(`${name}-thumb.jpg`, thumb.blob);
        if (r2.error) throw r2.error;
        patch(key, { status: "done", path: `${name}.jpg` });
      } catch (e) {
        patch(key, { status: "error", error: e instanceof Error && e.message ? `${t.failed} · ${e.message}` : t.failed });
      }
    }
  }

  function remove(item: ImageItem) {
    onChange((prev) => prev.filter((x) => x.key !== item.key));
    if (item.preview.startsWith("blob:")) URL.revokeObjectURL(item.preview);
    // Bu oturumda yüklenip kaydedilmemiş dosya: depodan hemen sil. Kayıtlı görseller kayıtta silinir.
    if (item.fresh && item.path) {
      void browserClient().storage.from("catalog").remove([item.path, item.path.replace(/\.jpg$/, "-thumb.jpg")]);
    }
  }

  function move(from: number, to: number) {
    if (to < 0 || to >= items.length || from === to) return;
    onChange((prev) => {
      const next = prev.slice();
      const [x] = next.splice(from, 1);
      next.splice(to, 0, x);
      return next;
    });
  }

  const isFileDrag = (e: React.DragEvent) => Array.from(e.dataTransfer.types).includes("Files");

  return (
    <div>
      <div
        onDragOver={(e) => {
          if (!isFileDrag(e)) return;
          e.preventDefault();
          setOver(true);
        }}
        onDragLeave={() => setOver(false)}
        onDrop={(e) => {
          if (!isFileDrag(e)) return;
          e.preventDefault();
          setOver(false);
          void add(Array.from(e.dataTransfer.files));
        }}
        className={cx(
          "flex flex-wrap items-center gap-x-2 gap-y-1 rounded-box border border-dashed px-4 py-4 text-sm",
          over ? "border-sea bg-sea-wash" : invalid ? "border-signal bg-paper" : "border-ink-3 bg-paper",
        )}
      >
        <ImagePlus aria-hidden className="size-5 text-ink-2" />
        <span className="text-ink-2">{t.drop}</span>
        <button type="button" onClick={() => input.current?.click()} className="font-semibold text-sea underline-offset-2 hover:underline">
          {t.pick}
        </button>
        <span className="t-data ml-auto text-xs text-ink-3-text">{fill(t.count, { n: items.length, max })}</span>
        <input
          ref={input}
          type="file"
          accept={ACCEPT.join(",")}
          multiple
          className="sr-only"
          tabIndex={-1}
          aria-hidden
          data-testid="image-input"
          onChange={(e) => {
            void add(Array.from(e.target.files ?? []));
            e.target.value = "";
          }}
        />
      </div>
      <p className="mt-1 text-xs text-ink-3-text">{t.hint}</p>
      {notes.map((n) => (
        <p key={n} role="alert" className="mt-1 text-xs text-signal-ink">
          {n}
        </p>
      ))}

      {items.length > 0 && (
        <>
          <ol className="mt-3 grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-4">
            {items.map((it, i) => (
              <li
                key={it.key}
                draggable={it.status === "done"}
                onDragStart={(e) => {
                  setDrag(i);
                  e.dataTransfer.effectAllowed = "move";
                  e.dataTransfer.setData("text/plain", String(i));
                }}
                onDragOver={(e) => {
                  if (drag == null) return;
                  e.preventDefault();
                }}
                onDrop={(e) => {
                  if (drag == null) return;
                  e.preventDefault();
                  move(drag, i);
                  setDrag(null);
                }}
                onDragEnd={() => setDrag(null)}
                data-image-path={it.path ?? ""}
                className={cx(
                  "relative flex min-w-0 flex-col overflow-hidden rounded-box border bg-paper",
                  it.status === "error" ? "border-signal" : "border-line",
                  drag === i && "opacity-50",
                  it.status === "done" && "cursor-grab active:cursor-grabbing",
                )}
              >
                <div className="relative aspect-[4/3] bg-ground">
                  <img src={it.preview} alt="" className="size-full object-cover" draggable={false} />
                  {i === 0 && (
                    <span className="t-narrow absolute top-1.5 left-1.5 rounded-tag bg-ink px-1.5 py-0.5 text-[11px] font-semibold text-paper">
                      {t.cover}
                    </span>
                  )}
                  {(it.status === "resizing" || it.status === "uploading") && (
                    <span className="t-narrow absolute inset-x-0 bottom-0 bg-paper/90 px-2 py-1 text-xs text-ink-2">
                      {it.status === "resizing" ? t.resizing : t.uploading}
                    </span>
                  )}
                </div>
                <div className="flex items-center gap-1 border-t border-line px-1 py-1">
                  <span className="t-data min-w-0 flex-1 truncate px-1 text-[11px] text-ink-3-text" title={it.info}>
                    {it.status === "error" ? <span className="text-signal-ink">{it.error}</span> : `${i + 1}`}
                  </span>
                  <button
                    type="button"
                    onClick={() => move(i, i - 1)}
                    disabled={i === 0 || it.status !== "done"}
                    aria-label={t.moveLeft}
                    title={t.moveLeft}
                    className="flex size-8 items-center justify-center rounded-box text-ink-2 hover:bg-ground disabled:opacity-30"
                  >
                    <ChevronLeft aria-hidden className="size-4" />
                  </button>
                  <button
                    type="button"
                    onClick={() => move(i, i + 1)}
                    disabled={i === items.length - 1 || it.status !== "done"}
                    aria-label={t.moveRight}
                    title={t.moveRight}
                    className="flex size-8 items-center justify-center rounded-box text-ink-2 hover:bg-ground disabled:opacity-30"
                  >
                    <ChevronRight aria-hidden className="size-4" />
                  </button>
                  <button
                    type="button"
                    onClick={() => remove(it)}
                    disabled={it.status === "resizing" || it.status === "uploading"}
                    aria-label={fill(t.remove, { n: i + 1 })}
                    title={fill(t.remove, { n: i + 1 })}
                    className="flex size-8 items-center justify-center rounded-box text-signal-ink hover:bg-ground disabled:opacity-30"
                  >
                    <X aria-hidden className="size-4" />
                  </button>
                </div>
                {it.path && <input type="hidden" name="image" value={it.path} />}
              </li>
            ))}
          </ol>
          <p className="mt-1 text-xs text-ink-3-text">{t.reorder}</p>
        </>
      )}
    </div>
  );
}
