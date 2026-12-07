import "server-only";

/**
 * Yerel demo hesap ipucu (giriş sayfası). YALNIZ geliştirmede dolu.
 * `process.env.NODE_ENV` derleme anında sabitlenir; üretim derlemesinde üçlü ifadenin dalı ölü koddur ve
 * küçültücü dizgiyi siler → şifre hiçbir pakete ya da RSC yüküne girmez. Sözlüğe KOYMA (sözlük istemciye gider).
 */
export const DEMO_HINT: string | null =
  process.env.NODE_ENV !== "production"
    ? "Demo: comprador@trato.test · proveedor@trato.test · admin@trato.test — Trato2026!"
    : null;
