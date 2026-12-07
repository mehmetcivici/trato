/* eslint-disable @next/next/no-img-element --
 * Görseller Storage'a yüklenmeden önce istemcide iki boyuta küçültülür (BRIEF §2.2);
 * ayrıca bir optimizasyon katmanına (next/image + sharp) gerek yok. Bant genişliği kararı
 * burada, tek yerde verilir: veri tasarrufu açıksa her zaman küçük sürüm.
 */
import { publicUrl } from "@/data/storage";
import { cx } from "@/lib/cx";

export function ProductImage({
  path,
  alt,
  title,
  variant = "thumb",
  saveData = false,
  eager = false,
  noImageLabel,
  className,
}: {
  /** 'catalog' kovası yolu; null ise "görsel yok" durumu. */
  path: string | null;
  alt: string;
  /** Görsel yoksa zeminde yazılan ürün adı. */
  title: string;
  /** thumb: ≤360 px (liste/kart) · full: ≤1280 px (ürün sayfası) */
  variant?: "thumb" | "full";
  /** Save-Data başlığı ya da hesap ayarı: tam boy yerine küçük sürüm. */
  saveData?: boolean;
  eager?: boolean;
  noImageLabel?: string;
  className?: string;
}) {
  if (!path) {
    return (
      <div
        role="img"
        aria-label={noImageLabel ? `${title} — ${noImageLabel}` : title}
        className={cx("flex items-end bg-ground p-3", className)}
      >
        <span aria-hidden className="t-narrow line-clamp-3 text-sm leading-[18px] font-medium text-ink-3-text">
          {title}
        </span>
      </div>
    );
  }
  const thumb = variant === "thumb" || saveData;
  return (
    <img
      src={publicUrl("catalog", path, { thumb })}
      alt={alt}
      loading={eager ? "eager" : "lazy"}
      decoding="async"
      fetchPriority={eager ? "high" : undefined}
      width={thumb ? 360 : 1280}
      height={thumb ? 270 : 960}
      className={cx("bg-ground object-cover", className)}
    />
  );
}
