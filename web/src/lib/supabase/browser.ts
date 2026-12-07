"use client";

import { createBrowserClient } from "@supabase/ssr";
import type { Database } from "@/lib/database.types";
import { SUPABASE_KEY, SUPABASE_URL } from "./env";

type Client = ReturnType<typeof createBrowserClient<Database>>;
let client: Client | null = null;

/**
 * Tarayıcı istemcisi (tekil): Realtime abonelikleri ve oturum olayları için. Oturum çerezden okunur.
 *
 * Realtime yarışı (ölçüldü, docs/status/web-perf.md): oturum çerezden eşzamansız okunur; kanal `subscribe()`
 * belirteç gelmeden çağrılırsa `phx_join` anon anahtarla gider ve realtime-js belirteci katılım sürerken
 * gelen kanala sonradan itmez. Sonuç: abonelik `anon` rolünde kalır, sunucu ilgili tablodaki HER değişiklik
 * için `errors: ["Error 401: Unauthorized"]` taşıyan boş bir olay yollar ve her dinleyici `router.refresh()`
 * yapar (oturumlu her sayfada sürekli tam RSC yenilemesi + bağlantı önyüklemelerinin tekrarı).
 * Çözüm burada, tek yerde: `subscribe()` oturum belirteci Realtime'a verildikten sonra çalışır; hata taşıyan
 * (yetkisiz) postgres_changes olayları dinleyiciye hiç ulaşmaz.
 */
export function browserClient(): Client {
  if (client) return client;
  const sb = createBrowserClient<Database>(SUPABASE_URL, SUPABASE_KEY);
  const authReady: Promise<void> = sb.auth
    .getSession()
    .then(({ data }) => (data.session ? sb.realtime.setAuth(data.session.access_token) : undefined))
    .catch(() => undefined);
  const channel = sb.channel.bind(sb);
  const patched = new WeakSet<object>();
  sb.channel = (name, opts) => {
    const ch = channel(name, opts);
    // Aynı adla açık kanal varsa realtime-js aynı nesneyi döndürür: bir kez sarmala.
    if (patched.has(ch)) return ch;
    patched.add(ch);
    const on = ch.on.bind(ch) as (type: string, filter: object, cb: (p: unknown) => void) => typeof ch;
    (ch as { on: unknown }).on = (type: string, filter: object, cb: (p: unknown) => void) =>
      on(type, filter, type === "postgres_changes" ? (p) => !hasErrors(p) && cb(p) : cb);
    const subscribe = ch.subscribe.bind(ch);
    ch.subscribe = (cb, timeout) => {
      // Kanal bu arada removeChannel ile kaldırıldıysa hiç katılma.
      void authReady.then(() => {
        if (sb.getChannels().includes(ch)) subscribe(cb, timeout);
      });
      return ch;
    };
    return ch;
  };
  client = sb;
  return sb;
}

function hasErrors(p: unknown): boolean {
  const e = (p as { errors?: unknown } | null)?.errors;
  return Array.isArray(e) && e.length > 0;
}
