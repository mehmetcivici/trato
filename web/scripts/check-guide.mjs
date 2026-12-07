#!/usr/bin/env node
/**
 * Rehber / alt bilgi / lisanslar / SEO / kur ucu doğrulaması (gerçek Chrome + yerel Supabase).
 *   node scripts/check-guide.mjs            → denetimler (çıkış kodu 1 = başarısız var)
 *   node scripts/check-guide.mjs shots      → ayrıca ../docs/shots/web-guide-*-{390,1440}.png
 * Ortam: BASE (http://localhost:3100), CHROME, CRON_SECRET + SUPABASE_SECRET_KEY (yoksa .env.local'den okunur).
 */
import puppeteer from "puppeteer-core";
import { readFileSync, mkdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const OUT = path.resolve(here, "../../docs/shots");
const SHOTS = process.argv.includes("shots");

const env = { ...process.env };
try {
  for (const l of readFileSync(path.resolve(here, "../.env.local"), "utf8").split("\n")) {
    const m = /^([A-Z_]+)=(.*)$/.exec(l);
    if (m && !(m[1] in env)) env[m[1]] = m[2];
  }
} catch {}
const SB = env.NEXT_PUBLIC_SUPABASE_URL ?? "http://127.0.0.1:59321";
const SB_KEY = env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;

const LANGS = ["es", "tr", "en"];
const GUIDES = ["como-funciona", "costo-puesto", "incoterms", "pagos", "verificacion", "preguntas"];
let pass = 0;
const fails = [];
function ok(cond, msg) {
  if (cond) pass++;
  else {
    fails.push(msg);
    console.log("  FAIL", msg);
  }
}

const rest = async (q) => (await fetch(`${SB}/rest/v1/${q}`, { headers: { apikey: SB_KEY } })).json();
const products = (await rest("products?select=slug&status=eq.active&order=slug")).map((p) => p.slug);
const suppliers = (await rest("supplier_directory?select=slug,product_count&product_count=gt.0")).map((s) => s.slug);

const browser = await puppeteer.launch({ executablePath: CHROME, headless: true, args: ["--no-first-run", "--hide-scrollbars"] });
const page = await browser.newPage();
// Üretim derlemesinde tarayıcı önbelleğinden gelen önyüklemeleri (RSC prefetch) puppeteer "bitmedi" sayıyor;
// aynı sayfaya ikinci gidişte networkidle0 hiç gelmiyor. Sunucu ve tıklama sağlam (ölçüldü), bu yüzden önbellek kapalı.
for (const pg of [page]) await pg.setCacheEnabled(false);
const pageErrors = [];
page.on("pageerror", (e) => pageErrors.push(e.message));

async function inspect(url, width = 390) {
  await page.setViewport({ width, height: 900 });
  const res = await page.goto(BASE + url, { waitUntil: "networkidle0" });
  const info = await page.evaluate(() => {
    const q = (s) => document.querySelector(s);
    const ld = [...document.querySelectorAll('script[type="application/ld+json"]')].map((s) => {
      try {
        return JSON.parse(s.textContent);
      } catch {
        return "INVALID";
      }
    });
    const types = ld.flat().map((x) => (x === "INVALID" ? "INVALID" : x["@type"]));
    return {
      title: document.title,
      desc: q('meta[name="description"]')?.content ?? "",
      canonical: q('link[rel="canonical"]')?.href ?? "",
      hreflang: [...document.querySelectorAll('link[rel="alternate"][hreflang]')].map((l) => `${l.hreflang}=${l.href}`),
      ogTitle: q('meta[property="og:title"]')?.content ?? "",
      ogImage: q('meta[property="og:image"]')?.content ?? "",
      twCard: q('meta[name="twitter:card"]')?.content ?? "",
      ld,
      types,
      text: document.body.innerText,
      sw: document.documentElement.scrollWidth,
      cw: document.documentElement.clientWidth,
      htmlLang: document.documentElement.lang,
      h1: document.querySelectorAll("h1").length,
    };
  });
  return { status: res.status(), ...info };
}

function seo(label, u, i, { image = false, expectTypes = [] } = {}) {
  ok(i.status === 200, `${label}: HTTP ${i.status}`);
  ok(i.title.length > 0 && i.title.length <= 60, `${label}: başlık ${i.title.length} → "${i.title}"`);
  ok(i.desc.length >= 50 && i.desc.length <= 155, `${label}: açıklama ${i.desc.length}`);
  ok(i.canonical === BASE.replace(/\/$/, "") + u.split("?")[0] || i.canonical.endsWith(u.split("?")[0]), `${label}: kanonik ${i.canonical}`);
  const hl = i.hreflang.map((h) => h.split("=")[0]).sort().join(",");
  ok(hl === "en,es,tr,x-default", `${label}: hreflang ${hl}`);
  const xd = i.hreflang.find((h) => h.startsWith("x-default="));
  ok(xd?.includes("/es"), `${label}: x-default es değil (${xd})`);
  ok(i.ogTitle && i.twCard, `${label}: OG/Twitter eksik`);
  if (image) ok(i.ogImage && i.twCard === "summary_large_image", `${label}: OG görseli yok`);
  ok(!i.types.includes("INVALID"), `${label}: JSON-LD geçersiz JSON`);
  for (const t of ["Organization", "WebSite", ...expectTypes]) ok(i.types.includes(t), `${label}: JSON-LD ${t} yok (${i.types})`);
}

// ── 1. rehber sayfaları ──────────────────────────────────────────────────────────────────────
console.log("1) rehber sayfaları × 3 dil");
const lens = [];
for (const lang of LANGS)
  for (const slug of GUIDES) {
    const u = `/${lang}/ayuda/${slug}`;
    for (const w of [390, 1440]) {
      const i = await inspect(u, w);
      ok(i.status === 200, `${u}@${w}: HTTP ${i.status}`);
      ok(!/\{\{|\}\}/.test(i.text), `${u}: {{brand}} kalıntısı`);
      ok(i.sw <= i.cw, `${u}@${w}: yatay taşma sw=${i.sw} cw=${i.cw}`);
      ok(i.h1 === 1, `${u}: h1 sayısı ${i.h1}`);
      if (w === 390) {
        seo(u, u, i, { expectTypes: slug === "preguntas" ? ["BreadcrumbList", "FAQPage"] : ["BreadcrumbList"] });
        lens.push([u, i.title.length, i.desc.length]);
        if (slug === "preguntas") {
          const faq = i.ld.flat().find((x) => x["@type"] === "FAQPage");
          ok(faq?.mainEntity?.length === 17 && faq.mainEntity.every((q) => q.name && q.acceptedAnswer?.text), `${u}: FAQPage 17 soru + yanıt`);
        }
        ok(!i.text.includes("Trato · Trato"), `${u}: çift marka`);
      }
    }
  }
console.log("   en uzun başlık/açıklama:", Math.max(...lens.map((l) => l[1])), Math.max(...lens.map((l) => l[2])));

// ── 2. diğer halka açık sayfalar ──────────────────────────────────────────────────────────────
console.log("2) halka açık sayfalarda SEO (kanonik, hreflang, OG, JSON-LD)");
const slug0 = products.includes("espagueti-500g") ? "espagueti-500g" : products[0];
for (const lang of LANGS) {
  for (const p of ["", "/solicitudes", "/ayuda", "/creditos"]) {
    const u = `/${lang}${p}`;
    const i = await inspect(u);
    seo(u, u, i, { expectTypes: p === "/ayuda" ? [] : [] });
    if (p === "") ok(i.title.length <= 60, `${u}: ana sayfa başlığı`);
    const w = await inspect(u, 1440);
    ok(w.sw <= w.cw, `${u}@1440: yatay taşma`);
    ok(i.sw <= i.cw, `${u}@390: yatay taşma sw=${i.sw}`);
  }
  const u = `/${lang}/producto/${slug0}`;
  const i = await inspect(u);
  seo(u, u, i, { image: true, expectTypes: ["Product"] });
  const prod = i.ld.flat().find((x) => x["@type"] === "Product");
  const of = prod?.offers;
  ok(of?.["@type"] === "Offer" && of.priceCurrency === "USD" && typeof of.price === "number" && of.eligibleQuantity?.value > 0 && of.seller?.name, `${u}: Offer alanları ${JSON.stringify(of)?.slice(0, 160)}`);
  ok(prod?.image?.length > 0 && prod?.name, `${u}: Product ad/görsel`);
}

// ── 3. alt bilgi ──────────────────────────────────────────────────────────────────────────────
console.log("3) alt bilgi");
for (const [lang, path] of [["es", ""], ["tr", "/solicitudes"], ["en", "/ayuda/pagos"]]) {
  for (const w of [390, 1440]) {
    await page.setViewport({ width: w, height: 900 });
    await page.goto(`${BASE}/${lang}${path}`, { waitUntil: "networkidle0" });
    const f = await page.evaluate(() => {
      const el = document.querySelector("footer");
      if (!el) return null;
      const links = [...el.querySelectorAll("a:not([hreflang])")].map((a) => a.getAttribute("href"));
      const nav = document.querySelector('nav[aria-label][class*="fixed"], nav.fixed');
      const fr = el.getBoundingClientRect();
      const bottom = [...document.querySelectorAll("nav")].find((n) => getComputedStyle(n).position === "fixed");
      const br = bottom?.getBoundingClientRect();
      const last = el.querySelector("p:last-of-type")?.getBoundingClientRect();
      return { links, langLinks: el.querySelectorAll("a[hreflang]").length, text: el.innerText, lastBottom: last?.bottom, bottomTop: br?.top, docH: document.documentElement.scrollHeight, vh: innerHeight };
    });
    ok(f, `footer yok ${lang}${path}@${w}`);
    if (!f) continue;
    ok(f.links.filter((h) => h.startsWith(`/${lang}/ayuda/`)).length === 6, `${lang}${path}@${w}: 6 rehber bağlantısı`);
    ok(f.links.some((h) => h.endsWith("/creditos")), `${lang}${path}@${w}: lisans bağlantısı`);
    ok(f.langLinks === 3, `${lang}${path}@${w}: dil seçimi ${f.langLinks}`);
    ok(/Bs\./.test(f.text) && /\d{3}[.,]\d{2}/.test(f.text), `${lang}${path}@${w}: BCV kuru "${f.text.match(/BCV[^\n]*/)?.[0]}"`);
  }
}
// mobilde en alta kaydırınca alt gezinme son satırı örtmemeli
await page.setViewport({ width: 390, height: 800 });
await page.goto(`${BASE}/es`, { waitUntil: "networkidle0" });
await page.evaluate(() => window.scrollTo(0, document.documentElement.scrollHeight));
const clr = await page.evaluate(() => {
  const legal = [...document.querySelectorAll("footer p")].pop().getBoundingClientRect();
  const nav = [...document.querySelectorAll("nav")].find((n) => getComputedStyle(n).position === "fixed")?.getBoundingClientRect();
  return { legalBottom: legal.bottom, navTop: nav?.top };
});
ok(clr.navTop && clr.legalBottom <= clr.navTop, `mobil: son satır alt gezinmeyle çakışıyor ${JSON.stringify(clr)}`);

// ── 4. sitemap + robots ───────────────────────────────────────────────────────────────────────
console.log("4) sitemap.xml / robots.txt");
const sm = await (await fetch(`${BASE}/sitemap.xml`)).text();
const locs = [...sm.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]);
const site = BASE.replace(/\/$/, "");
for (const lang of LANGS) {
  for (const s of products) ok(locs.includes(`${site}/${lang}/producto/${s}`), `sitemap: ${lang}/producto/${s} yok`);
  for (const s of suppliers) ok(locs.includes(`${site}/${lang}/proveedores/${s}`), `sitemap: ${lang}/proveedores/${s} yok`);
  for (const s of GUIDES) ok(locs.includes(`${site}/${lang}/ayuda/${s}`), `sitemap: ${lang}/ayuda/${s} yok`);
  for (const p of ["", "/solicitudes", "/ayuda", "/creditos"]) ok(locs.includes(`${site}/${lang}${p}`), `sitemap: ${lang}${p} yok`);
}
ok(/xhtml:link[^>]+hreflang="x-default"/.test(sm) && /hreflang="tr"/.test(sm) && /hreflang="en"/.test(sm), "sitemap: hreflang alternatifleri");
ok(!locs.some((l) => /mensajes|pedidos|cuenta|ingresar/.test(l)), "sitemap: özel sayfa sızmış");
console.log(`   sitemap: ${locs.length} adres, ${products.length} ürün, ${suppliers.length} tedarikçi`);
const robots = await (await fetch(`${BASE}/robots.txt`)).text();
for (const lang of LANGS) for (const p of ["mensajes", "pedidos", "cuenta", "proveedor/"]) ok(robots.includes(`Disallow: /${lang}/${p}`), `robots: /${lang}/${p} kapalı değil`);
ok(robots.includes("Disallow: /api/"), "robots: /api/");
ok(!/Disallow: \/(es|tr|en)\/proveedores/.test(robots) && !/Disallow: \/(es|tr|en)\/?$/m.test(robots), "robots: halka açık yol kapanmış");
ok(/Sitemap: .+\/sitemap\.xml/.test(robots), "robots: Sitemap satırı");

// ── 5. lisanslar sayfası ──────────────────────────────────────────────────────────────────────
console.log("5) /creditos");
const cr = await rest("product_images?select=path&credit=not.is.null");
const cc = await rest("categories?select=slug&image_credit=not.is.null");
for (const lang of LANGS) {
  await page.setViewport({ width: 1440, height: 900 });
  await page.goto(`${BASE}/${lang}/creditos`, { waitUntil: "networkidle0" });
  const c = await page.evaluate(() => ({
    rows: document.querySelectorAll("section li").length,
    lic: [...document.querySelectorAll('section a[rel~="license"]')].length,
    // kaynak bağlantısı: lisans bağlantısı (rel=license) sayılmaz; Pixabay/Unsplash lisans adresleri de aynı alan adında
    src: [...document.querySelectorAll(
      ["wikimedia", "openverse", "pixabay.com", "unsplash.com"].map((h) => `section li a:not([rel~='license'])[href*='${h}']`).join(", "),
    )].length,
    srcs: [...document.querySelectorAll("section li img")].map((i) => i.src),
  }));
  // tembel yüklenen küçük görseller: adreslerin hepsi gerçekten 200 dönmeli
  const codes = await Promise.all(c.srcs.map(async (u) => (await fetch(u, { method: "HEAD" })).status));
  c.broken = codes.filter((x) => x !== 200).length;
  ok(c.rows === cr.length + cc.length, `${lang}/creditos: satır ${c.rows} ≠ ${cr.length + cc.length}`);
  ok(c.lic >= c.rows * 0.95, `${lang}/creditos: lisans bağlantısı ${c.lic}/${c.rows}`);
  ok(c.src >= c.rows * 0.95, `${lang}/creditos: kaynak bağlantısı ${c.src}/${c.rows}`);
  ok(c.broken === 0, `${lang}/creditos: kırık küçük görsel ${c.broken}`);
}

// ── 6. kur ucu ────────────────────────────────────────────────────────────────────────────────
console.log("6) POST /api/fx/refresh");
const post = (headers = {}) => fetch(`${BASE}/api/fx/refresh`, { method: "POST", headers });
ok((await post()).status === 401, "fx: yetkisiz 401 değil");
ok((await post({ Authorization: "Bearer yanlis" })).status === 401, "fx: yanlış anahtar 401 değil");
ok((await fetch(`${BASE}/api/fx/refresh`)).status === 405, "fx: GET 405 değil");
if (!env.CRON_SECRET) console.log("   CRON_SECRET tanımsız → doğru anahtarla çağrı atlandı");
else {
  const count = async () => (await (await fetch(`${SB}/rest/v1/fx_rates?select=id,rate,source,fetched_at&order=id.desc&limit=1`, { headers: { apikey: env.SUPABASE_SECRET_KEY ?? SB_KEY } })).json())[0];
  const before = await count();
  const r = await post({ Authorization: `Bearer ${env.CRON_SECRET}` });
  const body = await r.json();
  console.log("   doğru anahtar →", r.status, JSON.stringify(body));
  if (r.status === 200) {
    const after = await count();
    ok(after.id > before.id && after.source === "BCV (dolarapi)" && Number(after.rate) === body.rate, `fx: yeni satır yazılmadı ${JSON.stringify({ before, after })}`);
    console.log("   yeni satır:", JSON.stringify(after));
  } else ok(false, `fx: gerçek çağrı ${r.status} ${JSON.stringify(body)} (dış servis erişilemiyor olabilir)`);
}

ok(pageErrors.length === 0, `sayfa hataları: ${pageErrors.slice(0, 3).join(" | ")}`);

// ── ekran görüntüleri ─────────────────────────────────────────────────────────────────────────
if (SHOTS) {
  mkdirSync(OUT, { recursive: true });
  const set = {
    indice: "/es/ayuda",
    costo: "/es/ayuda/costo-puesto",
    faq: "/es/ayuda/preguntas",
    creditos: "/es/creditos",
    pie: "/es/solicitudes",
    "costo-tr": "/tr/ayuda/costo-puesto",
  };
  for (const [name, u] of Object.entries(set))
    for (const w of [390, 1440]) {
      await page.setViewport({ width: w, height: 900 });
      await page.goto(BASE + u, { waitUntil: "networkidle0" });
      if (name === "faq") await page.evaluate(() => document.querySelectorAll("details")[1]?.setAttribute("open", ""));
      const h = await page.evaluate(() => document.documentElement.scrollHeight);
      await page.setViewport({ width: w, height: Math.min(h, 6000) });
      await new Promise((r) => setTimeout(r, 300));
      await page.screenshot({ path: path.join(OUT, `web-guide-${name}-${w}.png`), fullPage: false });
    }
  console.log("   görüntüler →", OUT);
}

await browser.close();
console.log(`\n${pass} geçti, ${fails.length} başarısız`);
process.exit(fails.length ? 1 : 0);
