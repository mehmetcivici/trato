/**
 * Çevrimdışı mesaj kuyruğu (localStorage). Gönderilemeyen mesaj burada `client_id` ile bekler;
 * bağlantı gelince aynı `client_id` ile tekrar gönderilir (send_message tekrarı tek satır döndürür).
 * Depolama erişilemezse (gizli pencere vb.) kuyruk yalnız bellekte yaşar.
 */
export type OutboxEntry = {
  conversation_id: string;
  client_id: string;
  body: string;
  lang: "es" | "tr" | "en";
  kind: "text" | "product";
  product_id: string | null;
  created_at: string;
};

const KEY = "trato_outbox_v1";
let memory: OutboxEntry[] = [];

function read(): OutboxEntry[] {
  try {
    const raw = localStorage.getItem(KEY);
    return raw ? (JSON.parse(raw) as OutboxEntry[]) : [];
  } catch {
    return memory;
  }
}
function write(xs: OutboxEntry[]) {
  memory = xs;
  try {
    localStorage.setItem(KEY, JSON.stringify(xs));
  } catch {
    // bellekte kalır
  }
}

export const outbox = {
  list: (conversationId?: string) => read().filter((e) => !conversationId || e.conversation_id === conversationId),
  add: (e: OutboxEntry) => write([...read().filter((x) => x.client_id !== e.client_id), e]),
  remove: (clientId: string) => write(read().filter((x) => x.client_id !== clientId)),
};
