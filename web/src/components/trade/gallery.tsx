"use client";

import { useState } from "react";
import type { ImageCredit } from "@/data/types";
import { cx } from "@/lib/cx";
import { ProductImage } from "./product-image";

/** CC BY / BY-SA (ve diğer atıf isteyen lisanslar) için yazar + lisans gösterilir; CC0/kamu malında gerekmez. */
function needsAttribution(c: ImageCredit | null | undefined): c is ImageCredit {
  if (!c?.license) return false;
  return !/^(cc0|public domain)/i.test(c.license.trim());
}

/** Ürün galerisi: büyük görsel + küçük resim düğmeleri + lisans satırı. Görsel yoksa "görsel yok" durumu. */
export function Gallery({
  images,
  title,
  saveData,
  labels,
}: {
  images: { id: string; path: string; credit?: ImageCredit | null }[];
  title: string;
  saveData: boolean;
  labels: { photos: string; photo: string; noImage: string; credit: string };
}) {
  const [i, setI] = useState(0);
  const current = images[i];
  const photoLabel = (n: number) => labels.photo.replace("{n}", String(n)).replace("{total}", String(images.length));
  const credit = current?.credit;
  return (
    <section aria-label={labels.photos} className="min-w-0">
      <div className="overflow-hidden rounded-box border border-line bg-paper">
        <ProductImage
          path={current?.path ?? null}
          alt={current ? `${title} — ${photoLabel(i + 1)}` : title}
          title={title}
          variant="full"
          saveData={saveData}
          eager
          noImageLabel={labels.noImage}
          className="aspect-[4/3] w-full [&>span]:text-lg [&>span]:leading-6"
        />
      </div>
      {needsAttribution(credit) && (
        <p className="t-data mt-1 truncate text-[11px] text-ink-3-text">
          {credit.source_url ? (
            <a href={credit.source_url} target="_blank" rel="noopener noreferrer" className="hover:underline">
              {labels.credit.replace("{author}", credit.author ?? "—").replace("{license}", credit.license ?? "")}
            </a>
          ) : (
            labels.credit.replace("{author}", credit.author ?? "—").replace("{license}", credit.license ?? "")
          )}
          {credit.license_url && (
            <>
              {" · "}
              <a href={credit.license_url} target="_blank" rel="noopener noreferrer license" aria-label={credit.license ?? undefined} className="hover:underline">
                ↗
              </a>
            </>
          )}
        </p>
      )}
      {images.length > 1 && (
        <ul className="mt-2 flex gap-2">
          {images.map((img, n) => (
            <li key={img.id}>
              <button
                type="button"
                onClick={() => setI(n)}
                aria-label={photoLabel(n + 1)}
                aria-pressed={n === i}
                className={cx("block overflow-hidden rounded-box border-2", n === i ? "border-sea" : "border-transparent hover:border-line")}
              >
                <ProductImage path={img.path} alt="" title={title} className="h-14 w-[75px]" />
              </button>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}
