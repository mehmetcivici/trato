import { cx } from "@/lib/cx";

/**
 * İmza öge 2 — Hacim çubuğu.
 * Bir 40HC'nin yandan görünüş oranında (≈ 5:1) dikdörtgen; yükün kapladığı m³ dolu `sea`,
 * boş kısım oluklu sac (ince dikey çizgiler). Uçlarda köşe dikmeleri. Alıcının kendi
 * sevkiyatını planlaması için (teklif formu: "40HC'de %x yer tutar"); paylaşım/rezervasyon değil.
 */
export function VolumeBar({
  capacity,
  used,
  label,
  className,
}: {
  /** Bir konteynerin kullanılabilir m³'ü (40HC ≈ 68). */
  capacity: number;
  /** Yükün hacmi (m³); kapasiteyi aşan kısım çizilmez. */
  used: number;
  label: string;
  className?: string;
}) {
  const pct = `${Math.max(0, Math.min(100, (used / capacity) * 100))}%`;
  const seaLines = "repeating-linear-gradient(90deg, color-mix(in srgb, var(--color-paper) 13%, transparent) 0 1px, transparent 1px 4px)";
  return (
    <div
      role="img"
      aria-label={label}
      className={cx("corrugated relative aspect-[5/1] w-full overflow-hidden rounded-tag border border-ink-2", className)}
    >
      <div className="absolute inset-y-0 left-[3px] right-[3px] flex">
        {used > 0 && <span className="h-full bg-sea" style={{ width: pct, backgroundImage: seaLines }} />}
      </div>
      {/* köşe dikmeleri */}
      <span aria-hidden className="absolute inset-y-0 left-0 w-[3px] bg-ink-2" />
      <span aria-hidden className="absolute inset-y-0 right-0 w-[3px] bg-ink-2" />
    </div>
  );
}
