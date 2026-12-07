#!/usr/bin/env node
/**
 * Yavaş ağ performans ölçümü (gerçek Chrome, ağ + CPU kısıtlaması).
 *
 *   node scripts/perf.mjs                       # varsayılan sayfa kümesi
 *   node scripts/perf.mjs /es /es/producto/x@comprador
 *   SAVE_DATA=1 node scripts/perf.mjs           # veri tasarrufu (Save-Data başlığı + trato_ds=1 çerezi)
 *   JSON=out.json node scripts/perf.mjs         # ham sonuçları dosyaya da yaz
 *
 * Ortam: BASE (http://localhost:3100), CHROME, DOWN_KBPS (400), UP_KBPS (400), RTT (400 ms), CPU (4),
 * QUIET (2000 ms: yükten sonra bu kadar ağ sessizliği → ölçüm biter), MAX_WAIT (60000 ms).
 * Sayfa yazımı: "/yol" ya da "/yol@hesap" (hesap: comprador | proveedor; şifre DEMO_PASSWORD ?? Trato2026!).
 *
 * Her sayfa iki kez açılır: ilk ziyaret (önbellek temiz) ve önbellekli ikinci ziyaret. Bayt =
 * aktarılan (sıkıştırılmış, başlık dahil). "Önyükleme" = load olayından sonra başlayan RSC istekleri
 * (Link prefetch) — kullanıcı tıklamadan harcanan bayt.
 */
import puppeteer from "puppeteer-core";
import { writeFileSync } from "node:fs";

const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const DOWN = Number(process.env.DOWN_KBPS ?? 400);
const UP = Number(process.env.UP_KBPS ?? 400);
const RTT = Number(process.env.RTT ?? 400);
const CPU = Number(process.env.CPU ?? 4);
const QUIET = Number(process.env.QUIET ?? 2000);
const MAX_WAIT = Number(process.env.MAX_WAIT ?? 60_000);
const SAVE_DATA = process.env.SAVE_DATA === "1";
const PASSWORD = process.env.DEMO_PASSWORD ?? "Trato2026!";

const DEFAULT_PAGES = [
  "/es",
  "/es/producto/juego-cubiertos-inox-5-piezas",
  "/es/proveedores/esenyurt-hijyen",
  "/es/ingresar",
  "/es/mensajes@comprador",
  "/es/pedidos@comprador",
];
const pages = process.argv.slice(2).length ? process.argv.slice(2) : DEFAULT_PAGES;

/** Sayfaya erken enjekte edilen gözlemciler: LCP, CLS, uzun görevler, hidrasyon anı. */
const OBSERVERS = () => {
  const p = (window.__perf = { lcp: 0, lcpEl: "", cls: 0, long: [], hydrated: 0 });
  new PerformanceObserver((l) => {
    for (const e of l.getEntries()) {
      p.lcp = e.startTime;
      p.lcpEl = e.element ? e.element.tagName + (e.url ? " " + e.url.split("/").pop() : "") : "";
    }
  }).observe({ type: "largest-contentful-paint", buffered: true });
  new PerformanceObserver((l) => {
    for (const e of l.getEntries()) {
      if (e.hadRecentInput) continue;
      p.cls += e.value;
      if (e.value > 0.01)
        p.shifts = (p.shifts ?? []).concat(
          `${e.value.toFixed(3)}@${Math.round(e.startTime)}:` +
            (e.sources ?? []).map((s) => (s.node?.nodeName ?? "?") + "." + String(s.node?.className ?? "").slice(0, 40)).join("+"),
        );
    }
  }).observe({ type: "layout-shift", buffered: true });
  new PerformanceObserver((l) => {
    for (const e of l.getEntries()) p.long.push([e.startTime, e.duration]);
  }).observe({ type: "longtask", buffered: true });
  // Hidrasyon: kabuktaki bir bağlantıya React olay özellikleri bağlandığı ilk an.
  const tick = () => {
    const a = document.querySelector("header a[href]");
    if (a && Object.keys(a).some((k) => k.startsWith("__reactProps"))) p.hydrated = performance.now();
    else requestAnimationFrame(tick);
  };
  requestAnimationFrame(tick);
};

const kind = (r) => {
  const u = r.url;
  if (r.type === "WebSocket" || u.startsWith("ws")) return "ws";
  if (r.rsc || /[?&]_rsc=/.test(u)) return "rsc";
  if (r.type === "Document") return "html";
  if (r.type === "Script") return "js";
  if (r.type === "Stylesheet") return "css";
  if (r.type === "Image") return "img";
  if (r.type === "Font") return "font";
  return "other";
};

const browser = await puppeteer.launch({ executablePath: CHROME, headless: true, args: ["--no-first-run"] });
const contexts = new Map();
async function contextFor(as) {
  if (contexts.has(as ?? "")) return contexts.get(as ?? "");
  const ctx = await browser.createBrowserContext();
  if (as) {
    const p = await ctx.newPage();
    await p.goto(`${BASE}/es/ingresar`, { waitUntil: "networkidle0" });
    await p.type("#email", `${as}@trato.test`);
    await p.type("#password", PASSWORD);
    await Promise.all([p.waitForNavigation({ waitUntil: "networkidle0" }), p.click("main form button[type=submit]")]);
    await p.close();
  }
  if (SAVE_DATA) {
    const host = new URL(BASE).hostname;
    await ctx.setCookie({ name: "trato_ds", value: "1", domain: host, path: "/" });
  }
  contexts.set(as ?? "", ctx);
  return ctx;
}

async function measure(ctx, url, { cold }) {
  const page = await ctx.newPage();
  await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true, hasTouch: true });
  if (SAVE_DATA) await page.setExtraHTTPHeaders({ "Save-Data": "on" });
  const cdp = await page.createCDPSession();
  await cdp.send("Network.enable");
  if (cold) await cdp.send("Network.clearBrowserCache");
  await cdp.send("Network.emulateNetworkConditions", {
    offline: false,
    latency: RTT,
    downloadThroughput: (DOWN * 1000) / 8,
    uploadThroughput: (UP * 1000) / 8,
  });
  await cdp.send("Emulation.setCPUThrottlingRate", { rate: CPU });
  await page.evaluateOnNewDocument(OBSERVERS);

  const reqs = new Map();
  let loadAt = Infinity;
  let last = Date.now();
  let t0 = 0;
  const ws = [];
  cdp.on("Network.requestWillBeSent", (e) => {
    last = Date.now();
    const h = e.request.headers;
    reqs.set(e.requestId, {
      url: e.request.url,
      type: e.type,
      rsc: "RSC" in h || "rsc" in h,
      prefetch: "Next-Router-Prefetch" in h || "next-router-prefetch" in h || "Next-Router-Segment-Prefetch" in h || "next-router-segment-prefetch" in h,
      at: e.timestamp,
      bytes: 0,
      cached: false,
      done: false,
    });
  });
  cdp.on("Network.requestServedFromCache", (e) => {
    const r = reqs.get(e.requestId);
    if (r) r.cached = true;
  });
  cdp.on("Network.responseReceived", (e) => {
    const r = reqs.get(e.requestId);
    if (r && e.response.fromDiskCache) r.cached = true;
  });
  cdp.on("Network.loadingFinished", (e) => {
    last = Date.now();
    const r = reqs.get(e.requestId);
    if (r) Object.assign(r, { bytes: e.encodedDataLength, done: true });
  });
  cdp.on("Network.loadingFailed", (e) => {
    last = Date.now();
    const r = reqs.get(e.requestId);
    if (r) r.done = true;
  });
  cdp.on("Network.webSocketCreated", (e) => ws.push(e.url));
  cdp.on("Page.loadEventFired", (e) => (loadAt = e.timestamp));
  await cdp.send("Page.enable");

  const started = Date.now();
  const nav = await page.goto(BASE + url, { waitUntil: "load", timeout: MAX_WAIT * 2 });
  t0 = [...reqs.values()][0]?.at ?? 0;
  // Ağ sessizliği bekle (önyüklemeler dahil).
  while (Date.now() - last < QUIET && Date.now() - started < MAX_WAIT) await new Promise((r) => setTimeout(r, 200));
  const perf = await page.evaluate(() => window.__perf);
  const timing = await page.evaluate(() => {
    const n = performance.getEntriesByType("navigation")[0];
    return { ttfb: n.responseStart, dcl: n.domContentLoadedEventEnd, load: n.loadEventEnd };
  });
  const imgs = await page.evaluate(() =>
    [...document.images].map((i) => {
      const r = i.getBoundingClientRect();
      return {
        src: (i.currentSrc || i.src).split("/").pop(),
        nat: i.naturalWidth,
        shown: Math.round(r.width),
        inView: r.top < innerHeight && r.bottom > 0 && r.width > 0,
        loading: i.getAttribute("loading"),
        complete: i.complete && i.naturalWidth > 0,
        sizes: i.getAttribute("sizes"),
      };
    }),
  );
  const out = { url, cold, status: nav?.status(), bytes: {}, count: {}, prefetch: { n: 0, bytes: 0 }, ws, imgs, timing, ...perf };
  let total = 0,
    n = 0;
  for (const r of reqs.values()) {
    const k = kind(r);
    const afterLoad = r.at > loadAt;
    if (k === "rsc" && (afterLoad || r.prefetch)) {
      out.prefetch.n++;
      out.prefetch.bytes += r.bytes;
      (out.prefetch.urls ??= []).push(`${(r.bytes / 1024).toFixed(1)}KB ${r.url.replace(BASE, "")}`);
      continue;
    }
    out.bytes[k] = (out.bytes[k] ?? 0) + r.bytes;
    out.count[k] = (out.count[k] ?? 0) + 1;
    total += r.bytes;
    n++;
  }
  out.total = total;
  out.requests = n;
  out.cachedHits = [...reqs.values()].filter((r) => r.cached).length;
  // TBT ≈ FCP sonrası uzun görevlerin 50 ms'yi aşan kısmı (FCP yerine 0'dan; fark küçük).
  out.tbt = Math.round(perf.long.reduce((a, [, d]) => a + Math.max(0, d - 50), 0));
  out.longTasks = perf.long.length;
  out.lastLongEnd = Math.round(perf.long.reduce((a, [s, d]) => Math.max(a, s + d), 0));
  out.tti = Math.round(Math.max(timing.dcl, out.lastLongEnd, perf.hydrated));
  out.t0 = t0;
  await page.close();
  return out;
}

const kb = (b) => (b ? (b / 1024).toFixed(1) : "0");
const results = [];
console.log(
  `# ${BASE} · ${DOWN}/${UP} kbit/s · RTT ${RTT} ms · CPU ${CPU}× · 390×844@2x${SAVE_DATA ? " · VERİ TASARRUFU" : ""}`,
);
console.log("sayfa | ziyaret | toplam KB | html | rsc | js | css | img | font | other | istek | önyükleme (n/KB) | ws | LCP ms | CLS | TBT ms | hidr ms | TTI≈ ms");
try {
  for (const spec of pages) {
    const [url, as] = spec.split("@");
    const ctx = await contextFor(as);
    for (const cold of [true, false]) {
      const r = await measure(ctx, url, { cold });
      r.as = as ?? null;
      results.push(r);
      const b = r.bytes;
      console.log(
        [
          spec,
          cold ? "ilk" : "2.",
          kb(r.total),
          kb(b.html),
          kb(b.rsc),
          kb(b.js),
          kb(b.css),
          kb(b.img),
          kb(b.font),
          kb(b.other),
          r.requests,
          `${r.prefetch.n}/${kb(r.prefetch.bytes)}`,
          r.ws.length,
          Math.round(r.lcp),
          r.cls.toFixed(3),
          r.tbt,
          Math.round(r.hydrated),
          r.tti,
        ].join(" | "),
      );
      if (r.shifts?.length) console.log(`   kayma: ${r.shifts.join("  ")}`);
      if (cold) {
        const big = r.imgs.filter((i) => i.nat && i.shown && i.nat > i.shown * 2 * 1.5);
        const eagerOff = r.imgs.filter((i) => !i.inView && i.loading !== "lazy");
        if (big.length) console.log(`   büyük görsel (doğal > 1.5× ekran@2x): ${big.map((i) => `${i.src} ${i.nat}px→${i.shown}css`).join(", ")}`);
        if (eagerOff.length) console.log(`   ekran dışı tembel olmayan: ${eagerOff.map((i) => i.src).join(", ")}`);
        if (process.env.DUMP) console.log(`   önyüklemeler: ${(r.prefetch.urls ?? []).join("  ")}`);
        console.log(`   LCP öğesi: ${r.lcpEl || "-"} · görsel ${r.imgs.length} (yüklenen ${r.imgs.filter((i) => i.complete).length})`);
      }
    }
  }
} finally {
  await browser.close();
}
if (process.env.JSON) writeFileSync(process.env.JSON, JSON.stringify(results, null, 2));
