import type { MetadataRoute } from "next";
import { langs } from "@/i18n/config";
import { absUrl } from "@/lib/seo";

/** Özel alanlar (oturumlu sayfalar, tedarikçi paneli, yönetim, API) taranmaz. Halka açık yollar açık. */
const PRIVATE = [
  "mensajes",
  "pedidos",
  "cuenta",
  "notificaciones",
  "ingresar",
  "registro",
  "solicitudes/nueva",
  // Tedarikçi paneli: eğik çizgili, çünkü /proveedores/<slug> (vitrin) halka açık.
  "proveedor/",
  "admin/",
];

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: "*",
        allow: "/",
        disallow: ["/api/", ...langs.flatMap((l) => PRIVATE.map((p) => `/${l}/${p}`))],
      },
    ],
    sitemap: absUrl("/sitemap.xml"),
  };
}
