/**
 * live-channel.ts birim testi: Realtime kanal yaşam döngüsü (abonelik reddinde yeniden deneme + tazeleme,
 * yeniden katılınca / çevrimiçi olunca kaçan olaylar için tazeleme).
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { retryDelay, startLive } from "./live-channel.ts";

function harness() {
  const opened: { topic: string; onStatus: (s: string) => void; closed: boolean }[] = [];
  const timers: { fn: () => void; ms: number; dead: boolean }[] = [];
  const listeners: Record<string, () => void> = {};
  let catchUps = 0;
  const stop = startLive({
    name: "t",
    open: (topic, onStatus) => {
      const h = { topic, onStatus, closed: false };
      opened.push(h);
      return h;
    },
    close: (h) => {
      h.closed = true;
    },
    onCatchUp: () => {
      catchUps++;
    },
    timers: {
      set: (fn, ms) => {
        const t = { fn, ms, dead: false };
        timers.push(t);
        return t;
      },
      clear: (t) => {
        if (t) (t as { dead: boolean }).dead = true;
      },
    },
    listen: (ev, fn) => {
      listeners[ev] = fn;
      return () => delete listeners[ev];
    },
  });
  const fire = () => {
    const t = timers.filter((x) => !x.dead).pop();
    assert.ok(t, "bekleyen zamanlayıcı yok");
    t.dead = true;
    t.fn();
    return t.ms;
  };
  return { opened, timers, listeners, stop, fire, catchUps: () => catchUps };
}

test("retryDelay: 2 s'den başlar, katlanır, 60 s'de durur", () => {
  assert.deepEqual([0, 1, 2, 3, 4, 5, 10].map(retryDelay), [2000, 4000, 8000, 16000, 32000, 60000, 60000]);
});

test("ilk SUBSCRIBED tazeleme yapmaz; yeniden katılım (ikinci SUBSCRIBED) tazeler", () => {
  const h = harness();
  h.opened[0].onStatus("SUBSCRIBED");
  assert.equal(h.catchUps(), 0);
  h.opened[0].onStatus("SUBSCRIBED");
  assert.equal(h.catchUps(), 1);
});

test("CHANNEL_ERROR: kanal kapatılır, bir kez tazelenir, artan aralıkla yeni konu adıyla yeniden açılır", () => {
  const h = harness();
  h.opened[0].onStatus("CHANNEL_ERROR");
  assert.equal(h.opened[0].closed, true);
  assert.equal(h.catchUps(), 1);
  assert.equal(h.fire(), 2000);
  assert.equal(h.opened.length, 2);
  assert.notEqual(h.opened[1].topic, h.opened[0].topic);
  h.opened[1].onStatus("TIMED_OUT");
  assert.equal(h.catchUps(), 1, "art arda hatada tekrar tekrar tazeleme yok");
  assert.equal(h.fire(), 4000);
  h.opened[2].onStatus("SUBSCRIBED");
  assert.equal(h.catchUps(), 2, "hatadan sonra katılınca kaçanlar için tazeler");
  h.opened[2].onStatus("CHANNEL_ERROR");
  assert.equal(h.fire(), 2000, "başarılı katılım sayacı sıfırlar");
});

test("eski kanalın geç gelen durumu yok sayılır", () => {
  const h = harness();
  h.opened[0].onStatus("CHANNEL_ERROR");
  h.fire();
  h.opened[0].onStatus("SUBSCRIBED");
  assert.equal(h.catchUps(), 1);
});

test("online olayı: tazeler; yeniden deneme bekliyorsa hemen bağlanır", () => {
  const h = harness();
  h.opened[0].onStatus("SUBSCRIBED");
  h.listeners.online();
  assert.equal(h.catchUps(), 1);
  h.opened[0].onStatus("CHANNEL_ERROR");
  h.listeners.online();
  assert.equal(h.opened.length, 2);
  assert.equal(h.timers.filter((t) => !t.dead).length, 0);
});

test("görünür olma: uzun süre gizli kaldıysa tazeler", () => {
  const h = harness();
  h.opened[0].onStatus("SUBSCRIBED");
  h.listeners.visible();
  assert.equal(h.catchUps(), 1);
});

test("stop: kanal kapanır, dinleyiciler ve zamanlayıcı temizlenir; sonra gelen durum etkisiz", () => {
  const h = harness();
  h.opened[0].onStatus("CHANNEL_ERROR");
  h.stop();
  assert.equal(h.timers.filter((t) => !t.dead).length, 0);
  assert.deepEqual(Object.keys(h.listeners), []);
  h.opened[0].onStatus("SUBSCRIBED");
  assert.equal(h.catchUps(), 1);
});

test("CLOSED (sunucu kapattı) hata gibi ele alınır; stop sonrası CLOSED yok sayılır", () => {
  const h = harness();
  h.opened[0].onStatus("SUBSCRIBED");
  h.opened[0].onStatus("CLOSED");
  assert.equal(h.catchUps(), 1);
  h.fire();
  h.stop();
  h.opened[1].onStatus("CLOSED");
  assert.equal(h.timers.filter((t) => !t.dead).length, 0);
});

test("createBackoff: tek bekleyen zamanlayıcı, 2/4/8 s, reset sayacı sıfırlar, cancel iptal eder", async () => {
  const { createBackoff } = await import("./live-channel.ts");
  const timers: { fn: () => void; ms: number; dead: boolean }[] = [];
  const b = createBackoff({
    set: (fn, ms) => {
      const t = { fn, ms, dead: false };
      timers.push(t);
      return t;
    },
    clear: (t) => {
      (t as { dead: boolean }).dead = true;
    },
  });
  let runs = 0;
  b.setTask(() => runs++);
  b.schedule();
  b.schedule();
  assert.equal(timers.length, 1);
  assert.equal(timers[0].ms, 2000);
  timers[0].fn();
  assert.equal(runs, 1);
  b.schedule();
  assert.equal(timers[1].ms, 4000);
  b.cancel();
  assert.equal(timers[1].dead, true);
  b.reset();
  b.schedule();
  assert.equal(timers[2].ms, 2000);
});

test("çevrimdışıyken kanal hatası tazeleme yapmaz (router.refresh çevrimdışı tam sayfa yüklemeye düşer); katılınca tazeler", () => {
  let online = false;
  let catchUps = 0;
  const opened: ((s: string) => void)[] = [];
  const timers: (() => void)[] = [];
  startLive({
    name: "o",
    open: (_t, onStatus) => {
      opened.push(onStatus);
      return opened.length;
    },
    close: () => undefined,
    onCatchUp: () => void catchUps++,
    timers: { set: (fn) => timers.push(fn), clear: () => undefined },
    listen: () => () => undefined,
    isOnline: () => online,
  });
  opened[0]("CHANNEL_ERROR");
  assert.equal(catchUps, 0);
  online = true;
  timers.shift()!();
  opened[1]("SUBSCRIBED");
  assert.equal(catchUps, 1);
});

test("whenOnline: çevrimdışıyken tazeleme atlanır (online olayı startLive'da zaten tazeler), çevrimiçiyken çalışır", async () => {
  const { whenOnline } = await import("./live-channel.ts");
  let online = false;
  let runs = 0;
  const f = whenOnline(() => void runs++, () => online);
  f();
  assert.equal(runs, 0);
  online = true;
  f();
  assert.equal(runs, 1);
});
