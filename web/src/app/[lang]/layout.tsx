import type { Metadata, Viewport } from "next";
import { notFound } from "next/navigation";
import "../globals.css";
import { archivo } from "../fonts";
import { brand } from "@/config/brand";
import { isLang, langs, type Lang } from "@/i18n/config";
import { getDict } from "@/i18n";
import { AppShell } from "@/components/shell/app-shell";
import { JsonLd } from "@/components/seo/json-ld";
import { SITE_URL, localUrl } from "@/lib/seo";

export function generateStaticParams() {
  return langs.map((lang) => ({ lang }));
}

export async function generateMetadata({ params }: LayoutProps<"/[lang]">): Promise<Metadata> {
  const { lang } = await params;
  if (!isLang(lang)) return {};
  const t = getDict(lang);
  return {
    title: { default: `${brand.name} · ${t.meta.title}`, template: `%s · ${brand.name}` },
    description: t.meta.description,
    applicationName: brand.name,
    metadataBase: new URL(SITE_URL),
    appleWebApp: { capable: true, title: brand.name, statusBarStyle: "default" },
    formatDetection: { telephone: false },
    icons: { apple: "/icons/apple-touch-icon.png" },
  };
}

export const viewport: Viewport = {
  themeColor: brand.themeColor,
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

export default async function RootLayout({ children, params }: LayoutProps<"/[lang]">) {
  // Geçersiz dil segmenti (/wp-login.php, /x.y/mensajes …): proxy noktalı yolları atlıyor; es'ye düşüp
  // 200 dönmek yerine 404 (cacheComponents ile dynamicParams=false kullanılamıyor).
  const raw = (await params).lang;
  if (!isLang(raw)) notFound();
  const lang: Lang = raw;
  const t = getDict(lang);
  return (
    <html lang={lang} className={archivo.variable}>
      {/* Sütun düzeni: kısa sayfalarda alt bilgi ekranın altına oturur (altında boş zemin kalmaz). */}
      <body className="flex min-h-dvh flex-col">
        <JsonLd data={siteLd(lang, t.meta.description)} />
        <AppShell lang={lang} t={t}>
          {children}
        </AppShell>
      </body>
    </html>
  );
}

/** Site genelinde Organization + WebSite (arama eylemi: pazar ana sayfası ?q=). */
function siteLd(lang: Lang, description: string) {
  return [
    {
      "@context": "https://schema.org",
      "@type": "Organization",
      name: brand.name,
      url: SITE_URL,
      logo: `${SITE_URL}/icons/icon-512.png`,
      description,
    },
    {
      "@context": "https://schema.org",
      "@type": "WebSite",
      name: brand.name,
      url: localUrl(lang, ""),
      inLanguage: lang,
      potentialAction: {
        "@type": "SearchAction",
        target: { "@type": "EntryPoint", urlTemplate: `${localUrl(lang, "")}?q={search_term_string}` },
        "query-input": "required name=search_term_string",
      },
    },
  ];
}
