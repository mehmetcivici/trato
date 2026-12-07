import type { browserClient } from "./browser";

export type BrowserClient = ReturnType<typeof browserClient>;

/**
 * Tarayıcı istemcisini (supabase-js + realtime, ≈69 KB gzip) ilk kullanımda ayrı bir parça olarak yükler.
 * Kabukta (her sayfada, oturumsuz ziyaretçi dahil) duran bileşenler bunu kullanmalı: statik içe aktarma
 * `browser.ts`'i kök düzenin giriş paketine sokar ve anonim sayfa da bu baytları indirir.
 */
export function loadBrowserClient(): Promise<BrowserClient> {
  return import("./browser").then((m) => m.browserClient());
}

/**
 * Effect içinde kullanım kalıbı: istemci yüklenince `setup` çalışır ve döndürdüğü temizleyici saklanır;
 * bileşen yükleme bitmeden ayrılırsa `setup` hiç çalışmaz.
 */
export function withBrowserClient(setup: (sb: BrowserClient) => () => void): () => void {
  let cancelled = false;
  let cleanup: (() => void) | null = null;
  void loadBrowserClient().then((sb) => {
    if (!cancelled) cleanup = setup(sb);
  });
  return () => {
    cancelled = true;
    cleanup?.();
  };
}
