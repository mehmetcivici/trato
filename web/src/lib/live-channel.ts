/**
 * Realtime kanal yaşam döngüsü (supabase-js'ten bağımsız, test edilebilir çekirdek).
 * - Abonelik reddi (`CHANNEL_ERROR`, `TIMED_OUT`, beklenmedik `CLOSED`): kanal kapatılır, bir kez tazelenir
 *   (`onCatchUp` → çağıran `router.refresh()`), artan aralıkla yeni konu adıyla yeniden açılır.
 *   Yeni konu adı: realtime-js aynı adlı, ayrılmakta olan kanalı geri verebilir.
 * - Yeniden katılım (ikinci ve sonraki `SUBSCRIBED`) ve `online`: kopukluk sırasında kaçan olaylar için tazeler
 *   (realtime-js geçmişi yeniden oynatmaz). Uzun süre gizli kalan sekme görünür olunca da tazeler.
 */
export type LiveStatus = "SUBSCRIBED" | "CHANNEL_ERROR" | "TIMED_OUT" | "CLOSED" | (string & {});

type Timers = { set: (fn: () => void, ms: number) => unknown; clear: (t: unknown) => void };
type Listen = (ev: "online" | "visible", fn: () => void) => () => void;

export const retryDelay = (attempt: number) => Math.min(60_000, 2000 * 2 ** attempt);

/** Sekme en az bu kadar gizli kaldıysa görünür olunca tazele. */
const HIDDEN_CATCHUP_MS = 30_000;

const browserListen: Listen = (ev, fn) => {
  if (typeof window === "undefined") return () => undefined;
  if (ev === "online") {
    window.addEventListener("online", fn);
    return () => window.removeEventListener("online", fn);
  }
  let hiddenAt = document.visibilityState === "hidden" ? Date.now() : 0;
  const onVis = () => {
    if (document.visibilityState === "hidden") hiddenAt = Date.now();
    else if (hiddenAt && Date.now() - hiddenAt >= HIDDEN_CATCHUP_MS) {
      hiddenAt = 0;
      fn();
    } else hiddenAt = 0;
  };
  document.addEventListener("visibilitychange", onVis);
  return () => document.removeEventListener("visibilitychange", onVis);
};

const navigatorOnline = () => typeof navigator === "undefined" || navigator.onLine !== false;

/**
 * Gecikmeli `router.refresh()` sarmalayıcısı: zamanlayıcı bağlantı koptuktan sonra dolarsa tazeleme atlanır
 * (Next ağ hatasında tam sayfa yüklemeye düşer → tarayıcının çevrimdışı sayfası, "En cola" kuyruğu kaybolur).
 * Kaçan tazeleme, bağlantı gelince `startLive`'ın `online` dinleyicisiyle yapılır.
 */
export function whenOnline(fn: () => void, isOnline: () => boolean = navigatorOnline): () => void {
  return () => {
    if (isOnline()) fn();
  };
}

export function startLive<H>(o: {
  name: string;
  /** Kanalı kurar, dinleyicileri bağlar ve abone olur; durum geri çağrısı `onStatus`'a iletilmeli. */
  open: (topic: string, onStatus: (status: LiveStatus) => void) => H;
  close: (h: H) => void;
  onCatchUp: () => void;
  timers?: Timers;
  listen?: Listen;
  /** Çevrimdışıyken tazeleme yapılmaz: Next'in router.refresh'i ağ hatasında tam sayfa yüklemeye düşer. */
  isOnline?: () => boolean;
}): () => void {
  const timers: Timers = o.timers ?? { set: (fn, ms) => setTimeout(fn, ms), clear: (t) => clearTimeout(t as ReturnType<typeof setTimeout>) };
  const listen = o.listen ?? browserListen;
  const isOnline = o.isOnline ?? navigatorOnline;
  let seq = 0;
  let attempt = 0;
  let joined = false;
  let failing = false;
  let disposed = false;
  let current: H | null = null;
  let retry: unknown = null;

  const connect = () => {
    retry = null;
    const h: H = o.open(`${o.name}:${++seq}`, (s) => onStatus(h, s));
    current = h;
  };

  const onStatus = (h: H, s: LiveStatus) => {
    if (disposed || h !== current) return;
    if (s === "SUBSCRIBED") {
      attempt = 0;
      if (joined || failing) o.onCatchUp();
      joined = true;
      failing = false;
      return;
    }
    if (s === "CHANNEL_ERROR" || s === "TIMED_OUT" || s === "CLOSED") {
      current = null;
      o.close(h);
      if (!failing && isOnline()) o.onCatchUp();
      failing = true;
      retry = timers.set(connect, retryDelay(attempt++));
    }
  };

  const offOnline = listen("online", () => {
    if (disposed) return;
    o.onCatchUp();
    if (current === null) {
      if (retry !== null) timers.clear(retry);
      connect();
    }
  });
  const offVisible = listen("visible", () => {
    if (!disposed && isOnline()) o.onCatchUp();
  });

  connect();

  return () => {
    disposed = true;
    if (retry !== null) timers.clear(retry);
    offOnline();
    offVisible();
    if (current !== null) o.close(current);
    current = null;
  };
}

/**
 * Artan aralıklı yeniden deneme zamanlayıcısı (sohbet "En cola" kuyruğu). `task` etkiden bağlanır;
 * `schedule()` bekleyen zamanlayıcı yoksa `retryDelay(n++)` sonra görevi çalıştırır; `reset()` başarıda sayacı sıfırlar.
 */
export function createBackoff(timers?: Timers) {
  const tm: Timers = timers ?? { set: (fn, ms) => setTimeout(fn, ms), clear: (t) => clearTimeout(t as ReturnType<typeof setTimeout>) };
  let n = 0;
  let timer: unknown = null;
  let task: () => void = () => undefined;
  return {
    setTask(fn: () => void) {
      task = fn;
    },
    schedule() {
      if (timer !== null) return;
      timer = tm.set(() => {
        timer = null;
        task();
      }, retryDelay(n++));
    },
    cancel() {
      if (timer !== null) tm.clear(timer);
      timer = null;
    },
    reset() {
      n = 0;
    },
  };
}
