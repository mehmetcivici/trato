#!/usr/bin/env node
/**
 * Ekran görüntüleri: gerçek Chrome (puppeteer-core) ile tam sayfa.
 *   node scripts/shots.mjs                       → varsayılan set → ../docs/shots/web-<ad>-<genişlik>.png
 *   node scripts/shots.mjs home=/es 390,1440     → tek sayfa
 *   node scripts/shots.mjs mensajes=/es/mensajes/<id>@comprador   → önce demo hesapla giriş (comprador|proveedor|admin)
 * Ortam: BASE (varsayılan http://localhost:3100), CHROME (Chrome yolu), OUT (çıktı klasörü)
 *   LANGS=es,tr  → her sayfayı bu dillerde de çeker (yoldaki /es öneki değişir; dosya adı web-<ad>-<dil>-<genişlik>)
 *   DPR=1        → piksel oranı (varsayılan: mobil 2, diğer 1)
 *   CHUNK=1600   → tam sayfayı bu yükseklikte parçalara böler (-p1, -p2 …); uzun sayfayı okunur tutar
 *   AUDIT=1      → görüntüye ek olarak kalite denetimi: yatay taşma, taşan metin, 44 px altı dokunma
 *                  hedefi (genişlik < 600), h1 sayısı / atlanan başlık düzeyi, etiketsiz alan/düğme,
 *                  alt'sız görsel, yinelenen id, AA altı kontrast, mobil alt gezinmenin içeriği örtmesi
 *
 * Tam sayfa çekimde tembel yüklenen görseller boş kalmasın diye görünüm yüksekliği
 * sayfa boyuna ayarlanır, sonra çekilir.
 */
import puppeteer from "puppeteer-core";
import { mkdir } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const OUT = process.env.OUT ?? path.resolve(here, "../../docs/shots");
const LANGS = process.env.LANGS ? process.env.LANGS.split(",") : null;
const DPR = process.env.DPR ? Number(process.env.DPR) : null;
const CHUNK = process.env.CHUNK ? Number(process.env.CHUNK) : 0;
const AUDIT = Boolean(process.env.AUDIT);

const DEFAULT_PAGES = {
  home: "/es",
  producto: "/es/producto/espagueti-500g",
  mensajes: "/es/mensajes/dca352d0-de25-4c10-a1a5-12c35c284848@comprador",
  "mensajes-proveedor": "/tr/mensajes/278084a8-4c5b-46f9-b396-c8cc074839f5@proveedor",
  ingresar: "/es/ingresar",
  registro: "/es/registro",
  design: "/design",
};

const args = process.argv.slice(2);
let pages = DEFAULT_PAGES;
let widths = [390, 1440];
for (const a of args) {
  if (/^\d+(,\d+)*$/.test(a)) widths = a.split(",").map(Number);
  else if (a.includes("=")) {
    if (pages === DEFAULT_PAGES) pages = {};
    const i = a.indexOf("=");
    pages[a.slice(0, i)] = a.slice(i + 1);
  }
}

/** Sayfa içinde çalışan denetim (AUDIT=1). Yalnız görünür ögeler; sonuçlar kısa metin satırları. */
function audit() {
  const W = document.documentElement.clientWidth;
  const mobile = W < 600;
  const d = (el) => {
    const id = el.id ? `#${el.id}` : "";
    const cls = typeof el.className === "string" && el.className ? `.${el.className.trim().split(/\s+/).slice(0, 4).join(".")}` : "";
    const txt = (el.getAttribute("aria-label") || el.innerText || el.value || "").trim().replace(/\s+/g, " ").slice(0, 30);
    return `${el.tagName.toLowerCase()}${id}${cls}${txt ? ` "${txt}"` : ""}`;
  };
  const visible = (el) => {
    const r = el.getBoundingClientRect();
    if (r.width < 1 || r.height < 1) return false;
    const cs = getComputedStyle(el);
    if (cs.visibility === "hidden" || cs.display === "none") return false;
    if (el.closest(".sr-only,[aria-hidden=true],[hidden]")) return false;
    // kapalı <details> içeriği (summary hariç) görünmez
    const det = el.closest("details:not([open])");
    if (det && !el.closest("summary")) return false;
    return true;
  };
  const clippedByAncestor = (el) => {
    for (let p = el.parentElement; p && p !== document.body; p = p.parentElement) {
      if (/(auto|scroll|hidden|clip)/.test(getComputedStyle(p).overflowX)) return true;
    }
    return false;
  };
  const out = { overflow: [], textSpill: [], smallTargets: [], headings: [], h1: 0, unlabeled: [], noAlt: [], dupIds: [], contrast: [], navCover: null };

  // 1) yatay taşma (yalnız kırpılmayan en dıştaki)
  for (const el of document.querySelectorAll("body *")) {
    const r = el.getBoundingClientRect();
    if (r.right > W + 1 && r.width > 0 && visible(el) && !clippedByAncestor(el)) {
      if (!el.parentElement || el.parentElement.getBoundingClientRect().right <= W + 1) out.overflow.push(`${d(el)} right=${Math.round(r.right)}`);
    }
  }
  // 2) kutusundan taşan metin (overflow görünür, metin kutudan geniş) — kesik/üst üste binme adayı
  for (const el of document.querySelectorAll("body *")) {
    if (!visible(el)) continue;
    const own = [...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim());
    if (!own) continue;
    const cs = getComputedStyle(el);
    if (cs.display === "inline") continue;
    if (el.scrollWidth > el.clientWidth + 2 && cs.overflowX === "visible") out.textSpill.push(`${d(el)} ${el.scrollWidth}>${el.clientWidth}`);
  }
  // 3) dokunma hedefleri
  if (mobile) {
    for (const el of document.querySelectorAll("a[href],button,input:not([type=hidden]),select,textarea,summary,[role=button],[role=tab]")) {
      if (!visible(el)) continue;
      let r = el.getBoundingClientRect();
      // onay kutusu/radyo: etiketi hedef sayılır
      if (el.matches("input[type=checkbox],input[type=radio]")) {
        const lab = el.closest("label") || (el.id && document.querySelector(`label[for="${el.id}"]`));
        if (lab) r = lab.getBoundingClientRect();
      }
      // paragraf içi metin bağlantısı muaf (WCAG 2.5.8 satır içi istisnası)
      if (el.tagName === "A" && getComputedStyle(el).display === "inline" && el.parentElement && /^(P|LI|SPAN|TD|DD)$/.test(el.parentElement.tagName) && el.parentElement.innerText.trim().length > el.innerText.trim().length + 3) continue;
      if (r.height < 43.5 || r.width < 24) out.smallTargets.push(`${d(el)} ${Math.round(r.width)}x${Math.round(r.height)}`);
    }
  }
  // 4) başlıklar
  let prev = 0;
  for (const h of document.querySelectorAll("h1,h2,h3,h4,h5,h6")) {
    // sr-only başlık sayılır; display:none atası olan sayılmaz (checkVisibility)
    if (!h.checkVisibility() || (!visible(h) && !h.closest(".sr-only"))) continue;
    const lv = Number(h.tagName[1]);
    if (lv === 1) out.h1++;
    if (prev && lv > prev + 1) out.headings.push(`h${prev}→h${lv} "${h.innerText.trim().slice(0, 30)}"`);
    prev = lv;
  }
  // 5) etiketsiz denetimler
  for (const el of document.querySelectorAll("input:not([type=hidden]),select,textarea")) {
    if (!visible(el) && !el.matches("input[type=checkbox],input[type=radio],input[type=file]")) continue;
    const named = el.labels?.length || el.getAttribute("aria-label") || el.getAttribute("aria-labelledby") || el.title;
    if (!named) out.unlabeled.push(d(el));
  }
  for (const el of document.querySelectorAll("a[href],button,[role=button]")) {
    if (!visible(el)) continue;
    const name = (el.innerText || "").trim() || el.getAttribute("aria-label") || el.getAttribute("aria-labelledby") || el.title || el.querySelector("img[alt]:not([alt=''])");
    if (!name) out.unlabeled.push(d(el));
  }
  for (const img of document.querySelectorAll("img")) if (!img.hasAttribute("alt")) out.noAlt.push(img.src.slice(-40));
  const ids = {};
  for (const el of document.querySelectorAll("[id]")) ids[el.id] = (ids[el.id] || 0) + 1;
  out.dupIds = Object.entries(ids).filter(([, n]) => n > 1).map(([k, n]) => `${k}×${n}`);
  // 6) kontrast (scripts/contrast.mjs ile aynı yöntem)
  const parse = (c) => {
    const m = c.match(/rgba?\(([^)]+)\)/);
    if (!m) {
      const n = c.match(/color\(srgb ([\d.]+) ([\d.]+) ([\d.]+)(?: \/ ([\d.]+))?\)/);
      return n ? [n[1] * 255, n[2] * 255, n[3] * 255, n[4] === undefined ? 1 : Number(n[4])] : null;
    }
    const p = m[1].split(/[ ,/]+/).filter(Boolean).map(Number);
    return [p[0], p[1], p[2], p[3] ?? 1];
  };
  const lum = ([r, g, b]) => {
    const f = (v) => ((v /= 255) <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
  };
  const bgOf = (el) => {
    for (let e = el; e; e = e.parentElement) {
      const cs = getComputedStyle(e);
      if (cs.backgroundImage !== "none" && e.tagName !== "BODY") return null;
      const c = parse(cs.backgroundColor);
      if (c && c[3] > 0.9) return c;
    }
    return [255, 255, 255, 1];
  };
  for (const el of document.querySelectorAll("body *")) {
    const own = [...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim());
    if (!own || !visible(el) || el.closest(":disabled,[disabled]")) continue;
    const cs = getComputedStyle(el);
    if (cs.opacity === "0") continue;
    const fg = parse(cs.color), bg = bgOf(el);
    if (!fg || !bg) continue;
    const mixed = [0, 1, 2].map((i) => fg[i] * fg[3] + bg[i] * (1 - fg[3]));
    const L1 = lum(mixed), L2 = lum(bg);
    const ratio = (Math.max(L1, L2) + 0.05) / (Math.min(L1, L2) + 0.05);
    const size = parseFloat(cs.fontSize), bold = Number(cs.fontWeight) >= 700;
    const large = size >= 24 || (bold && size >= 18.66);
    if (ratio < (large ? 3 : 4.5)) out.contrast.push(`${ratio.toFixed(2)} ${size}px ${d(el)}`);
  }
  // 7) alt gezinme sayfa sonunu örtüyor mu (sayfa sonuna kaydırınca son ögenin altı nav'ın üstünde mi)
  const nav = [...document.querySelectorAll("nav")].find((n) => getComputedStyle(n).position === "fixed" && visible(n));
  if (nav) {
    const navH = nav.getBoundingClientRect().height;
    const H = document.documentElement.scrollHeight;
    let maxBottom = 0;
    for (const el of document.querySelectorAll("main *, footer *")) {
      if (!visible(el) || nav.contains(el)) continue;
      const own = [...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim()) || el.matches("a,button,input,img");
      if (!own) continue;
      maxBottom = Math.max(maxBottom, el.getBoundingClientRect().bottom + scrollY);
    }
    if (maxBottom > H - navH) out.navCover = `son öge ${Math.round(maxBottom)} > ${Math.round(H - navH)} (nav ${Math.round(navH)})`;
  }
  for (const k of Object.keys(out)) if (Array.isArray(out[k])) out[k] = [...new Set(out[k])].slice(0, 15);
  return out;
}

await mkdir(OUT, { recursive: true });
const browser = await puppeteer.launch({
  executablePath: CHROME,
  headless: true,
  protocolTimeout: 120_000,
  args: ["--no-first-run", "--no-default-browser-check", "--hide-scrollbars"],
});
const report = [];
const contexts = new Map();
/** Demo hesapla oturum açılmış tarayıcı bağlamı (bağlam başına bir kez). */
async function contextFor(as) {
  if (!as) return browser.defaultBrowserContext();
  if (contexts.has(as)) return contexts.get(as);
  const ctx = await browser.createBrowserContext();
  const p = await ctx.newPage();
  await p.goto(`${BASE}/es/ingresar`, { waitUntil: "networkidle0", timeout: 90_000 });
  await p.type("#email", `${as}@trato.test`);
  await p.type("#password", process.env.DEMO_PASSWORD ?? "Trato2026!");
  await Promise.all([p.waitForNavigation({ waitUntil: "networkidle0", timeout: 90_000 }), p.click("main form button[type=submit]")]);
  await p.close();
  contexts.set(as, ctx);
  return ctx;
}
try {
  for (const [name, spec] of Object.entries(pages)) {
    const [url0, as] = spec.split("@");
    const ctx = await contextFor(as);
    for (const lang of LANGS ?? [null]) {
      const url = lang ? url0.replace(/^\/(es|tr|en)(?=\/|$|\?)/, `/${lang}`) : url0;
      for (const w of widths) {
        const dpr = DPR ?? (w < 600 ? 2 : 1);
        const page = await ctx.newPage();
        const errors = [];
        page.on("pageerror", (e) => errors.push(String(e)));
        page.on("console", (m) => m.type() === "error" && errors.push(m.text().slice(0, 200)));
        await page.setViewport({ width: w, height: w < 600 ? 844 : 900, deviceScaleFactor: dpr });
        // Bir sayfadaki hata (zaman aşımı vb.) tüm koşuyu düşürmesin: raporla, sonrakine geç.
        try {
          const res = await page.goto(BASE + url, { waitUntil: "networkidle0", timeout: 90_000 });
          await page.evaluate(() => document.fonts.ready);
          const findings = AUDIT ? await page.evaluate(audit) : undefined;
          const dims = await page.evaluate(() => ({
            h: Math.ceil(document.documentElement.scrollHeight),
            sw: document.documentElement.scrollWidth,
            cw: document.documentElement.clientWidth,
            keys: (document.body.innerText.match(/\b[a-z]+\.[a-z][A-Za-z.]+\b/g) || []).filter((k) => /^(nav|home|product|chat|quote|order|rfq|landed|price|common|supplier|states|design)\./.test(k)),
          }));
          await page.setViewport({ width: w, height: Math.min(dims.h, 16000), deviceScaleFactor: dpr });
          await new Promise((r) => setTimeout(r, 400));
          // 16000 px'ten uzun sayfada alttaki tembel görseller hiç yüklenmez: en çok 8 sn bekle.
          await page.evaluate(() =>
            Promise.race([
              Promise.all(
                Array.from(document.images).map((img) =>
                  img.complete ? null : new Promise((r) => { img.onload = img.onerror = r; }),
                ),
              ),
              new Promise((r) => setTimeout(r, 8000)),
            ]),
          );
          const stem = path.join(OUT, `web-${name}${lang ? `-${lang}` : ""}-${w}`);
          const files = [];
          const H = Math.min(dims.h, 16000);
          if (CHUNK && H > CHUNK * 1.15) {
            for (let y = 0, i = 1; y < H; y += CHUNK, i++) {
              const file = `${stem}-p${i}.png`;
              await page.screenshot({ path: file, clip: { x: 0, y, width: w, height: Math.min(CHUNK, H - y) } });
              files.push(path.relative(process.cwd(), file));
            }
          } else {
            await page.screenshot({ path: `${stem}.png`, fullPage: true });
            files.push(path.relative(process.cwd(), `${stem}.png`));
          }
          report.push({
            name,
            lang,
            w,
            status: res?.status(),
            height: dims.h,
            horizontalOverflow: dims.sw > dims.cw ? dims.sw - dims.cw : 0,
            rawKeys: dims.keys,
            errors,
            files,
            ...(findings ? { findings } : {}),
          });
        } catch (e) {
          report.push({ name, lang, w, error: String(e).slice(0, 200) });
        } finally {
          await page.close().catch(() => {});
        }
      }
    }
  }
} finally {
  await browser.close();
}
console.log(JSON.stringify(report, null, 2));
