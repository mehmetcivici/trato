/* eslint-disable @next/next/no-img-element -- tek dosyalık vektör logo, optimizasyon gerekmez */
import Link from "next/link";
import { brand } from "@/config/brand";
import { cx } from "@/lib/cx";

/** Geçici logo: çentikli etiket + küçük harf ad (public/brand/logo.svg, tek dosya). */
export function Logo({ href, className }: { href?: string; className?: string }) {
  const img = <img src={brand.logoPath} alt={brand.name} width={76} height={24} className={cx("h-6 w-auto", className)} />;
  return href ? (
    <Link href={href} className="inline-flex h-11 shrink-0 items-center rounded-tag">
      {img}
    </Link>
  ) : (
    img
  );
}
