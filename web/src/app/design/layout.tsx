import type { Metadata } from "next";
import "../globals.css";
import { archivo } from "../fonts";
import { brand } from "@/config/brand";

export const metadata: Metadata = {
  title: `${brand.name} · design`,
  robots: { index: false, follow: false },
};

/** Bileşen galerisi için ayrı kök düzen (dil kabuğu yok). */
export default function DesignLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="es" className={archivo.variable}>
      <body>{children}</body>
    </html>
  );
}
