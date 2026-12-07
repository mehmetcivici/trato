import { Archivo } from "next/font/google";

/**
 * Tek yazı ailesi: Archivo (değişken, wght 100–900 + wdth 62–125). Kendi sunucumuzdan
 * (next/font derlemede indirir). latin: ñ á é ü ç ı; latin-ext: ğ ş İ.
 *
 * `subsets` yalnız ÖN YÜKLENECEK dosyaları seçer; tüm alt kümelerin @font-face kuralları (unicode-range ile)
 * CSS'te yine durur. latin-ext (86 KB) burada değil: es/en sayfası onu hiç istemez, tr sayfası ve Türkçe
 * firma adları ilk kullanımda indirir (font-display: swap). Yavaş bağlantıda 86 KB'lık yüksek öncelikli
 * ön yükleme JS'in önüne geçiyordu (docs/status/web-perf.md).
 */
export const archivo = Archivo({
  subsets: ["latin"],
  axes: ["wdth"],
  display: "swap",
  variable: "--font-archivo",
});
