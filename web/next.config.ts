import type { NextConfig } from "next";
import path from "node:path";

const supabaseUrl = new URL(process.env.NEXT_PUBLIC_SUPABASE_URL ?? "http://127.0.0.1:59321");

const nextConfig: NextConfig = {
  // Paralel ajanlar: her biri kendi derleme klasörüyle çalışır (CONVENTIONS.md → "Çakışmasız çalışma").
  distDir: process.env.NEXT_DIST_DIR || ".next",
  cacheComponents: true,
  // Yardım rehberleri depo kökündeki content/ klasöründen okunur (lib/guide.ts). Barındırmada (sunucusuz
  // paketleme) bu dosyalar izlenip pakete girsin diye kök, web/ klasörünün bir üstüdür.
  outputFileTracingRoot: path.join(process.cwd(), ".."),
  outputFileTracingIncludes: { "/*": ["../content/**/*.md"] },
  partialPrefetching: true,
  poweredByHeader: false,
  devIndicators: false,
  // 127.0.0.1 üzerinden açılınca dev sunucusu HMR'ı reddedip sayfayı etkileşimsiz bırakıyordu.
  allowedDevOrigins: ["127.0.0.1"],
  images: {
    // Ürün görselleri Storage'dan (catalog kovası). Şimdilik <img> kullanılıyor; next/image'a geçilirse hazır.
    remotePatterns: [
      {
        protocol: supabaseUrl.protocol.replace(":", "") as "http" | "https",
        hostname: supabaseUrl.hostname,
        port: supabaseUrl.port,
        pathname: "/storage/v1/object/public/**",
      },
    ],
  },
  async headers() {
    // Nonce'suz CSP: Cache Components ile önceden üretilen sayfalarda nonce kullanılamıyor, bu yüzden
    // betik/stil için 'unsafe-inline' kalır; kazanç diğer yönergelerde (veri sızdırma hedefleri, gömme,
    // eklenti, <base> ve form hedefi kısıtı).
    const sb = supabaseUrl.origin;
    const sbWs = sb.replace(/^http/, "ws");
    const dev = process.env.NODE_ENV !== "production";
    const csp = [
      "default-src 'self'",
      `script-src 'self' 'unsafe-inline'${dev ? " 'unsafe-eval'" : ""}`,
      "style-src 'self' 'unsafe-inline'",
      `img-src 'self' data: blob: ${sb}`,
      "font-src 'self' data:",
      `connect-src 'self' ${sb} ${sbWs}`,
      `media-src 'self' blob: ${sb}`,
      "worker-src 'self' blob:",
      "manifest-src 'self'",
      "object-src 'none'",
      "base-uri 'self'",
      "form-action 'self'",
      "frame-ancestors 'none'",
    ].join("; ");
    const security = [
      { key: "Content-Security-Policy", value: csp },
      { key: "X-Content-Type-Options", value: "nosniff" },
      { key: "X-Frame-Options", value: "DENY" },
      { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
      { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=()" },
      ...(process.env.NODE_ENV === "production"
        ? [{ key: "Strict-Transport-Security", value: "max-age=31536000; includeSubDomains" }]
        : []),
    ];
    return [{ source: "/:path*", headers: security }];
  },
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
