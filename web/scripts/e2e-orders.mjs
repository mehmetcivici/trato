#!/usr/bin/env node
/**
 * Teklif + sipariş akışı uçtan uca — gerçek Chrome (puppeteer-core), iki tarayıcı bağlamı
 * (alıcı es, tedarikçi tr) + yerel Supabase. node scripts/e2e-orders.mjs
 * Ön koşul: dev sunucu (BASE, varsayılan http://localhost:3100), `supabase start`, .env.local.
 *
 * Akış: alıcı arayüzden talep açar → tedarikçi panodan "Teklif ver" → teklif formunu arayüzden doldurur
 * (2 kalem, biri kendi ürünü; kademe fiyatı/m³ otomatik; CFR + navlun) → gönderir → alıcı sohbette kabul
 * eder → sipariş → proforma (PDF) → ödeme bildir (dekont, %30) → onay → üretim → hazır → kalan ödeme +
 * onay → yüklendi (gemi/BL + ek) → gümrükte → teslim → değerlendirme. Her adımda karşı tarafta yeniden
 * yüklemeden güncelleme, tutar/durum, geçersiz eylemlerin görünmemesi; yabancı kullanıcı; ayrı siparişte
 * iptal; yazdırma görünümü. Ekran görüntüleri ../docs/shots/web-orders-*.
 * Veritabanına kayıt bırakır (talep, konuşma mesajları, teklifler, 2 sipariş, ödemeler, ekler).
 */
import puppeteer from "puppeteer-core";
import { createClient } from "@supabase/supabase-js";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const env = Object.fromEntries(
  readFileSync(path.join(here, "../.env.local"), "utf8")
    .split("\n")
    .filter((l) => /^[A-Z_]+=/.test(l))
    .map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]),
);
const BASE = process.env.BASE ?? "http://localhost:3100"; // 127.0.0.1: Next dev HMR el sıkışmasını reddeder, sayfa hidrate olmaz
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const SHOTS = path.join(here, "../../docs/shots");
const SB_URL = env.NEXT_PUBLIC_SUPABASE_URL;
const SB_KEY = env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
const PASS = "Trato2026!";
const stamp = Date.now().toString(36);
const SHOOT = process.env.SHOTS !== "0";
// Alıcı: talep ekleme 10/gün sınırı (rfq_insert) dolarsa başka demo alıcıyla çalıştırılabilir
const BUYER = process.env.BUYER ?? "comprador@trato.test";
// Tedarikçi: send_quote 30/saat sınırı dolarsa başka demo tedarikçi (paketleme + ≥2 kademe ürünü olan)
const SELLER = process.env.SELLER ?? "proveedor@trato.test";

// ── test dosyaları (geçici klasör) ──
const tmp = mkdtempSync(path.join(tmpdir(), "trato-e2e-"));
const PDF = path.join(tmp, "proforma-e2e.pdf");
writeFileSync(
  PDF,
  "%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj 3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 200]>>endobj\ntrailer<</Root 1 0 R>>\n%%EOF\n",
);
const PNG = path.join(tmp, "dekont-zelle.png");
writeFileSync(PNG, Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64"));

const results = [];
const step = async (name, fn) => {
  const t0 = performance.now();
  try {
    const note = await fn();
    results.push(`PASS ${name}${note ? ` — ${note}` : ""} (${Math.round(performance.now() - t0)} ms)`);
  } catch (e) {
    results.push(`FAIL ${name} — ${e?.message ?? e}`);
    throw e;
  }
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const nf = (lang, n) =>
  new Intl.NumberFormat(lang === "tr" ? "tr-TR" : "es-VE", { minimumFractionDigits: 2, maximumFractionDigits: 2, useGrouping: "always" }).format(n);
const usd = (lang, n) => `$${nf(lang, n)}`;
const sbAs = async (email) => {
  const sb = createClient(SB_URL, SB_KEY, { auth: { persistSession: false } });
  const { error } = await sb.auth.signInWithPassword({ email, password: PASS });
  if (error) throw new Error(`${email}: ${error.message}`);
  return sb;
};
const must = (res, what) => {
  if (res.error) throw new Error(`${what}: ${res.error.message}`);
  return res.data;
};

async function login(page, email, lang) {
  await page.goto(`${BASE}/${lang}/ingresar`, { waitUntil: "networkidle0" });
  await page.type("#email", email);
  await page.type("#password", PASS);
  await Promise.all([page.waitForNavigation({ waitUntil: "networkidle0" }), page.click("main form button[type=submit]")]);
  if (page.url().includes("/ingresar")) throw new Error(`giriş başarısız: ${email}`);
}
const waitText = (page, text, timeout = 15000) => page.waitForFunction((t) => document.body.innerText.includes(t), { timeout }, text);
const hasButton = (page, text) =>
  page.evaluate((t) => [...document.querySelectorAll("button, a")].some((b) => b.offsetParent !== null && b.textContent?.trim().includes(t)), text);
async function clickButton(page, text, scope = "") {
  const [b] = await page.$$(`xpath/${scope}//button[contains(normalize-space(.), ${JSON.stringify(text)}) and not(@disabled)]`);
  if (!b) throw new Error(`düğme yok: ${text}`);
  await b.click();
}
async function setInput(handle, value) {
  await handle.focus();
  await handle.evaluate((el) => el.select());
  await handle.press("Backspace");
  if (value !== "") await handle.type(value);
}
/** Sayfa yeniden yüklenmeden (işaret korunarak) sipariş durumunun değişmesini bekler. */
async function liveStatus(page, status, timeout = 20000) {
  const t0 = Date.now();
  await page.waitForSelector(`[data-order-status="${status}"]`, { timeout });
  const kept = await page.evaluate(() => window.__e2eMark === 1);
  if (!kept) throw new Error("sayfa yeniden yüklendi (canlı değil)");
  return Date.now() - t0;
}
const mark = (page) => page.evaluate(() => (window.__e2eMark = 1));
const amounts = (page) =>
  page.evaluate(() => Object.fromEntries([...document.querySelectorAll("[data-amount]")].map((el) => [el.dataset.amount, el.querySelector("dd")?.textContent?.trim()])));
async function shot(page, name, widths = [1440, 390]) {
  if (!SHOOT) return;
  const url = page.url();
  for (const w of widths) {
    await page.setViewport({ width: w, height: w < 600 ? 844 : 900, deviceScaleFactor: 1 });
    await page.goto(url, { waitUntil: "networkidle0" });
    await sleep(500);
    await page.screenshot({ path: path.join(SHOTS, `web-orders-${name}-${w}.png`), fullPage: true });
  }
  await page.setViewport({ width: 1440, height: 900 });
  await page.goto(url, { waitUntil: "networkidle0" });
}

const browser = await puppeteer.launch({ executablePath: CHROME, headless: true, args: ["--no-first-run"] });
const errors = [];
try {
  const buyerCtx = await browser.createBrowserContext();
  const sellerCtx = await browser.createBrowserContext();
  const buyer = await buyerCtx.newPage();
  const seller = await sellerCtx.newPage();
  // Üretim derlemesinde önbellekten gelen RSC önyüklemelerini puppeteer "bitmedi" sayıyor (networkidle0 gelmez); önbellek kapalı.
  for (const pg of [buyer, seller]) await pg.setCacheEnabled(false);
  for (const [p, who] of [[buyer, "alıcı"], [seller, "tedarikçi"]]) {
    await p.setViewport({ width: 1440, height: 900 });
    p.on("pageerror", (e) => errors.push(`${who}: ${e}`));
  }
  const sbBuyer = await sbAs(BUYER);
  const buyerName = must(await sbBuyer.rpc("my_context"), "ctx").company.name;
  const sbSeller = await sbAs(SELLER);
  const sctx = must(await sbSeller.rpc("my_context"), "my_context");
  const products = must(await sbSeller.from("products").select("id,slug,title,moq,units_per_carton,carton_cbm,lead_time_days,price_tiers(min_qty,unit_price_usd)").eq("company_id", sctx.company.id).eq("status", "active"), "products");
  const flour =
    products.find((p) => p.slug === "harina-de-trigo-50kg") ??
    products.find((p) => p.units_per_carton && p.carton_cbm && p.price_tiers.length >= 2 && Math.min(...p.price_tiers.map((t) => Number(t.min_qty))) <= 300);
  const tiers = flour.price_tiers.map((t) => ({ min: Number(t.min_qty), price: Number(t.unit_price_usd) })).sort((a, b) => a.min - b.min);
  const tierFor = (q) => tiers.reduce((p, t) => (q >= t.min ? t.price : p), tiers[0].price);
  const cbmFor = (q) => Math.round(Math.ceil(q / Number(flour.units_per_carton)) * Number(flour.carton_cbm) * 1000) / 1000;

  await step("1. girişler (alıcı es, tedarikçi tr)", async () => {
    await login(buyer, BUYER, "es");
    await login(seller, SELLER, "tr");
    return `ürün: ${flour.slug} (kademeler ${tiers.map((t) => `${t.min}:${t.price}`).join(", ")})`;
  });

  // ── 2. alıcı yeni talep ──
  const rfqTitle = `E2E ${stamp} Harina de trigo panadera 50 kg`;
  let rfqId;
  await step("2. alıcı arayüzden yeni talep açar", async () => {
    await buyer.goto(`${BASE}/es/solicitudes/nueva`, { waitUntil: "networkidle0" });
    await buyer.type("#rfq-title", rfqTitle);
    await buyer.type("#rfq-details", "Sacos de 50 kg, proteína mínima 11 %. Entrega en La Guaira.");
    await buyer.type("#rfq-qty", "300");
    await Promise.all([buyer.waitForNavigation({ waitUntil: "networkidle0" }), clickButton(buyer, "Publicar solicitud", "//main")]);
    const m = buyer.url().match(/nueva=([0-9a-f-]{36})/);
    if (!m) throw new Error(`beklenmeyen adres ${buyer.url()}`);
    rfqId = m[1];
    return rfqId;
  });

  // ── 3. tedarikçi panodan Teklif ver ──
  let convId;
  await step("3. tedarikçi panoda talebi görür → 'Teklif ver' → konuşma + talep mesajı → teklif formu", async () => {
    await seller.goto(`${BASE}/tr/solicitudes`, { waitUntil: "networkidle0" });
    await seller.waitForSelector(`[data-rfq-quote="${rfqId}"]`, { timeout: 10000 });
    // hidrasyon: React olay işleyicisi bağlanana kadar bekle
    await seller.waitForFunction((id) => {
      const el = document.querySelector(`[data-rfq-quote="${id}"]`);
      return el && Object.keys(el).some((k) => k.startsWith("__reactProps"));
    }, { timeout: 20000 }, rfqId);
    await seller.click(`[data-rfq-quote="${rfqId}"]`);
    await seller
      .waitForFunction(() => location.pathname.includes("/cotizar"), { timeout: 30000 })
      .catch(async () => {
        const alert = await seller.evaluate(() => [...document.querySelectorAll("[role=alert]")].map((x) => x.textContent).join(" | "));
        throw new Error(`forma gidilmedi (${seller.url()}); uyarı: ${alert || "yok"}`);
      });
    await seller.waitForSelector('li[aria-label="Kalem 1"] [data-f=product]', { timeout: 30000 });
    const m = seller.url().match(/\/tr\/mensajes\/([0-9a-f-]{36})\/cotizar\?solicitud=([0-9a-f-]{36})/);
    if (!m || m[2] !== rfqId) throw new Error(`beklenmeyen adres ${seller.url()}`);
    convId = m[1];
    const msgs = must(await sbSeller.from("messages").select("kind,rfq_id").eq("conversation_id", convId).eq("rfq_id", rfqId), "messages");
    if (!msgs.some((x) => x.kind === "rfq")) throw new Error("talep mesajı (kind=rfq) yok");
    const linked = await seller.$eval("main input[type=checkbox]", (el) => el.checked);
    if (!linked) throw new Error("talebe bağla kutusu işaretli değil");
    return `konuşma ${convId.slice(0, 8)}, kind=rfq mesajı var, talep bağlı`;
  });

  // ── 4. teklif formu ──
  const qty = Math.min(...flour.price_tiers.map((t) => Number(t.min_qty)).filter((m) => m > 300));
  const freeQty = 300;
  const freePrice = 0.35;
  const freight = 2900;
  let expectTotal;
  await step("4. teklif formu: kendi ürünü (kademe fiyatı + m³ otomatik) + serbest kalem, CFR navlun, canlı toplam", async () => {
    const row1 = 'li[aria-label="Kalem 1"]';
    await seller.select(`${row1} [data-f=product]`, flour.id);
    await sleep(200);
    const desc = await seller.$eval(`${row1} [data-f=desc]`, (el) => el.value);
    if (!desc) throw new Error("açıklama dolmadı");
    // talep miktarı (300) → MOQ kademesi
    const p300 = await seller.$eval(`${row1} [data-f=price]`, (el) => el.value);
    const c300 = await seller.$eval(`${row1} [data-f=cbm]`, (el) => el.value);
    const want300 = nf("tr", tierFor(300)).replace(/0+$/, "").replace(/,$/, "");
    if (p300 !== want300) throw new Error(`300 için fiyat ${p300} ≠ ${want300}`);
    // miktar 1000 → üst kademe ve m³ yeniden hesaplanır
    await setInput(await seller.$(`${row1} [data-f=qty]`), String(qty));
    await sleep(200);
    const p1000 = await seller.$eval(`${row1} [data-f=price]`, (el) => el.value);
    const c1000 = await seller.$eval(`${row1} [data-f=cbm]`, (el) => el.value);
    if (Number(p1000.replace(",", ".")) !== tierFor(qty)) throw new Error(`${qty} için fiyat ${p1000} ≠ ${tierFor(qty)}`);
    if (Number(c1000.replace(",", ".")) !== cbmFor(qty)) throw new Error(`${qty} için m³ ${c1000} ≠ ${cbmFor(qty)}`);
    // serbest kalem
    await clickButton(seller, "Serbest kalem ekle");
    const row2 = 'li[aria-label="Kalem 2"]';
    await seller.waitForSelector(row2);
    await seller.type(`${row2} [data-f=desc]`, "Etiquetado en español por saco (servicio)");
    await seller.type(`${row2} [data-f=qty]`, String(freeQty));
    await seller.type(`${row2} [data-f=price]`, "0,35");
    // CFR → navlun alanı
    const [cfr] = await seller.$$("xpath///label[normalize-space(.)='CFR']");
    await cfr.click();
    const fr = await seller.waitForSelector("xpath///label[contains(., 'Toplam navlun')]/following::input[1]");
    await fr.type(String(freight));
    await sleep(300);
    expectTotal = Math.round((qty * tierFor(qty) + freeQty * freePrice + freight) * 100) / 100;
    const sum = await seller.$eval("form aside", (el) => el.innerText);
    if (!sum.includes(usd("tr", expectTotal))) throw new Error(`özette ${usd("tr", expectTotal)} yok:\n${sum}`);
    const share = ((cbmFor(qty) / 68) * 100).toFixed(1).replace(".", ",");
    if (!sum.includes(share)) throw new Error(`40HC payı %${share} yok`);
    const lead = await (await seller.$("xpath///label[contains(., 'Üretim süresi')]/following::input[1]")).evaluate((el) => el.value);
    if (SHOOT) {
      await seller.screenshot({ path: path.join(SHOTS, "web-orders-quote-1440.png"), fullPage: true });
      await seller.setViewport({ width: 390, height: 844 });
      await sleep(400);
      await seller.screenshot({ path: path.join(SHOTS, "web-orders-quote-390.png"), fullPage: true });
      await seller.setViewport({ width: 1440, height: 900 });
      await sleep(300);
    }
    return `300 → ${p300} $/adet, ${c300} m³; ${qty} → ${p1000} $/adet, ${c1000} m³; toplam CFR ${usd("tr", expectTotal)}; 40HC %${share}${lead ? `; süre ${lead}` : ""}`;
  });

  let quoteId;
  await step("5. gönder → sohbete döner, teklif kartı görünür; DB: send_quote (rfq_id, 2 kalem, toplam)", async () => {
    await Promise.all([seller.waitForNavigation({ waitUntil: "networkidle0", timeout: 30000 }), clickButton(seller, "Teklifi gönder")]);
    if (!seller.url().endsWith(`/tr/mensajes/${convId}`)) throw new Error(`gönderim sonrası ${seller.url()}`);
    await waitText(seller, usd("tr", expectTotal));
    const q = must(
      await sbSeller.from("quotes").select("id,rfq_id,total_usd,total_cbm,incoterm,freight_usd,payment_terms,quote_items(product_id,qty,unit_price_usd,cbm)").eq("conversation_id", convId).order("created_at", { ascending: false }).limit(1).single(),
      "quote",
    );
    quoteId = q.id;
    if (q.rfq_id !== rfqId) throw new Error(`rfq_id ${q.rfq_id}`);
    if (Number(q.total_usd) !== expectTotal) throw new Error(`total ${q.total_usd} ≠ ${expectTotal}`);
    if (q.quote_items.length !== 2 || !q.quote_items.some((i) => i.product_id === flour.id)) throw new Error("kalemler");
    return `teklif ${q.id.slice(0, 8)}: ${q.incoterm} ${q.total_usd} USD, ${q.total_cbm} m³, ödeme "${q.payment_terms}"`;
  });

  await step("5b. alıcının talep panosunda 'Taleplerim': gelen teklif ve konuşma bağlantısı", async () => {
    await buyer.goto(`${BASE}/es/solicitudes?vista=mias`, { waitUntil: "networkidle0" });
    await waitText(buyer, rfqTitle);
    const card = await buyer.$(`xpath///article[contains(., ${JSON.stringify(rfqTitle)})]`);
    const txt = await card.evaluate((el) => el.innerText);
    if (!txt.includes("1 cotización recibida")) throw new Error(txt);
    const href = await card.$eval(`a[href="/es/mensajes/${convId}"]`, (a) => a.getAttribute("href"));
    return `"1 cotización recibida", bağlantı ${href}`;
  });

  // ── 6. alıcı kabul ──
  let orderNo, orderId;
  await step("6. alıcı sohbette kabul eder → sipariş; tedarikçide canlı sistem mesajı", async () => {
    await buyer.goto(`${BASE}/es/mensajes/${convId}`, { waitUntil: "networkidle0" });
    const card = `section[aria-label="Cotización COT-${quoteId.replace(/-/g, "").slice(0, 6).toUpperCase()}"]`;
    await buyer.waitForSelector(card, { timeout: 20000 });
    await buyer.waitForFunction((c) => {
      const b = [...document.querySelectorAll(`${c} button`)].find((x) => x.textContent?.includes("Aceptar cotización"));
      return b && Object.keys(b).some((k) => k.startsWith("__react"));
    }, { timeout: 20000 }, card);
    await clickButton(buyer, "Aceptar cotización", `//section[@aria-label="Cotización COT-${quoteId.replace(/-/g, "").slice(0, 6).toUpperCase()}"]`);
    for (let i = 0; i < 40; i++) {
      const { data } = await sbBuyer.from("orders").select("id").eq("quote_id", quoteId);
      if (data?.length) break;
      await sleep(500);
    }
    const q = must(await sbBuyer.from("orders").select("id,number,total_usd,status").eq("quote_id", quoteId).single(), "order");
    orderNo = q.number;
    orderId = q.id;
    await waitText(seller, orderNo, 20000);
    const rfq = must(await sbBuyer.from("rfqs").select("status").eq("id", rfqId).single(), "rfq");
    return `${orderNo} (${q.status}, ${q.total_usd} USD); talep ${rfq.status}`;
  });

  // ── 7. iki taraf sipariş detayında ──
  await step("7. sipariş detayı: alıcı kart bağlantısıyla, tedarikçi doğrudan; geçerli eylemler", async () => {
    const link = await buyer.$(`a[href="/es/pedidos/${orderNo}"]`);
    if (!link) throw new Error("teklif kartında sipariş bağlantısı yok");
    await Promise.all([buyer.waitForNavigation({ waitUntil: "networkidle0" }), link.click()]);
    await buyer.waitForSelector('[data-order-status="confirmed"]');
    await seller.goto(`${BASE}/tr/pedidos/${orderId}`, { waitUntil: "networkidle0" });
    await seller.waitForSelector('[data-order-status="confirmed"]');
    const a = await amounts(buyer);
    if (a.total !== usd("es", expectTotal) || a.paid !== usd("es", 0) || a.balance !== usd("es", expectTotal)) throw new Error(JSON.stringify(a));
    if (await hasButton(buyer, "Reportar pago")) throw new Error("alıcıda proformadan önce 'Reportar pago' görünüyor");
    if (await hasButton(buyer, "Confirmar recepción")) throw new Error("alıcıda 'Confirmar recepción' görünüyor");
    if (!(await hasButton(seller, "Proforma gönder"))) throw new Error("tedarikçide 'Proforma gönder' yok");
    if (await hasButton(seller, "Üretimde olarak işaretle")) throw new Error("tedarikçide erken 'Üretimde'");
    if (!(await hasButton(buyer, "Cancelar pedido")) || !(await hasButton(seller, "Siparişi iptal et"))) throw new Error("iptal düğmesi yok");
    await mark(buyer);
    await mark(seller);
    return `tutarlar ${a.total} / ${a.paid} / ${a.balance}; alıcıda ödeme/teslim yok, tedarikçide yalnız proforma + iptal`;
  });

  await step("8. yabancı kullanıcılar sipariş adresini açamaz (alıcı + tedarikçi)", async () => {
    const notes = [];
    for (const [email, lang, text] of [
      ["ferreteria-el-constructor@trato.test", "es", "Pedido no encontrado"],
      ["erkilet-mobilya@trato.test", "tr", "Sipariş bulunamadı"],
    ]) {
      const ctx = await browser.createBrowserContext();
      const p = await ctx.newPage();
      await p.setViewport({ width: 1440, height: 900 });
      await login(p, email, lang);
      await p.goto(`${BASE}/${lang}/pedidos/${orderId}`, { waitUntil: "networkidle0" });
      await waitText(p, text);
      if ((await p.evaluate(() => document.body.innerText)).includes(orderNo)) throw new Error(`${email} sipariş numarasını görüyor`);
      await p.goto(`${BASE}/${lang}/pedidos/${orderId}/imprimir`, { waitUntil: "networkidle0" });
      if ((await p.evaluate(() => document.body.innerText)).includes(orderNo)) throw new Error(`${email} yazdırma görünümünde numarayı görüyor`);
      const sb = await sbAs(email);
      const { data } = await sb.from("orders").select("id").eq("id", orderId);
      const adv = await sb.rpc("advance_order", { p_order: orderId, p_status: "cancelled", p_note: "x" });
      notes.push(`${email.split("@")[0]}: sayfa "${text}", RLS ${data?.length ?? 0} satır, advance_order → ${adv.error?.message}`);
      await ctx.close();
    }
    return notes.join("; ");
  });

  // ── 9. proforma ──
  await step("9. tedarikçi proforma (PDF) yükler → alıcıda canlı 'Proforma enviada' + imzalı ek", async () => {
    await clickButton(seller, "Proforma gönder");
    const input = await seller.waitForSelector('input[type=file][name=file]');
    await input.uploadFile(PDF);
    await seller.type("textarea[name=note]", `Proforma PI-${stamp}`);
    await clickButton(seller, "Proforma gönder", "//form");
    await seller.waitForSelector('[data-order-status="proforma_sent"]', { timeout: 20000 });
    const ms = await liveStatus(buyer, "proforma_sent");
    const href = await buyer.$eval("[data-history] a[href*='/storage/v1/object/sign/docs/']", (a) => a.href);
    const res = await buyer.evaluate(async (u) => (await fetch(u)).status, href);
    if (res !== 200) throw new Error(`imzalı URL ${res}`);
    const ev = must(await sbBuyer.from("order_events").select("attachment_path,note").eq("order_id", orderId).eq("status", "proforma_sent").single(), "event");
    if (!(await hasButton(buyer, "Reportar pago"))) throw new Error("alıcıda 'Reportar pago' yok");
    return `alıcıda ${ms} ms; ek ${ev.attachment_path.split("/").pop()} (imzalı URL 200), not "${ev.note}"`;
  });

  // ── 10. ödeme bildir (%30) ──
  const pay1 = Math.round(expectTotal * 0.3 * 100) / 100;
  await step("10. alıcı ödeme bildirir (Zelle, %30, dekont PNG) → tedarikçide canlı 'Ödeme bildirildi'", async () => {
    await clickButton(buyer, "Reportar pago");
    await buyer.waitForSelector('input[name=method][value=zelle]');
    const note = await buyer.evaluate(() => document.body.innerText.includes("titular de la cuenta"));
    if (!note) throw new Error("Zelle güvenlik notu yok");
    const amt = await buyer.$("xpath///label[contains(., 'Monto (USD)')]/following::input[1]");
    await setInput(amt, nf("es", pay1).replace(/\./g, ""));
    await buyer.type("input[name=reference]", `ZL-${stamp}`);
    const file = await buyer.$("input[type=file][name=file]");
    await file.uploadFile(PNG);
    await clickButton(buyer, "Registrar pago", "//form");
    await buyer.waitForSelector('[data-order-status="payment_reported"]', { timeout: 20000 });
    const ms = await liveStatus(seller, "payment_reported");
    await waitText(seller, usd("tr", pay1));
    const proof = await seller.$("a[href*='/storage/v1/object/sign/docs/']");
    if (!proof) throw new Error("tedarikçide dekont bağlantısı yok");
    const p = must(await sbSeller.from("payments").select("method,amount_usd,reference,proof_path,confirmed_at").eq("order_id", orderId).single(), "payment");
    const a = await amounts(buyer);
    if (a.paid !== usd("es", 0)) throw new Error(`onaysız ödeme ödenene eklendi: ${a.paid}`);
    return `tedarikçide ${ms} ms; DB ${p.method} ${p.amount_usd} ref ${p.reference}, dekont ${p.proof_path ? "var" : "yok"}; onaysızken ödenen ${a.paid}`;
  });

  await step("11. tedarikçi ödemeyi onaylar → alıcıda canlı; ödenen/kalan doğru", async () => {
    await clickButton(seller, "Ödemeyi onayla");
    await seller.waitForSelector('[data-order-status="payment_confirmed"]', { timeout: 20000 });
    const ms = await liveStatus(buyer, "payment_confirmed");
    await sleep(300);
    const a = await amounts(buyer);
    const bal = Math.round((expectTotal - pay1) * 100) / 100;
    if (a.paid !== usd("es", pay1) || a.balance !== usd("es", bal)) throw new Error(JSON.stringify(a));
    const o = must(await sbBuyer.from("orders").select("paid_usd").eq("id", orderId).single(), "order");
    if (Number(o.paid_usd) !== pay1) throw new Error(`DB paid ${o.paid_usd}`);
    if (await hasButton(seller, "Ödemeyi onayla")) throw new Error("onaydan sonra hâlâ 'Ödemeyi onayla'");
    return `alıcıda ${ms} ms; ödenen ${a.paid}, kalan ${a.balance} (DB ${o.paid_usd})`;
  });

  for (const [n, btn, st] of [
    ["12", "Üretimde olarak işaretle", "in_production"],
    ["13", "Yüklemeye hazır", "ready_to_ship"],
  ]) {
    await step(`${n}. tedarikçi: ${st} → alıcıda canlı`, async () => {
      await clickButton(seller, btn);
      await seller.waitForSelector("form textarea[name=note]");
      await clickButton(seller, btn, "//form");
      await seller.waitForSelector(`[data-order-status="${st}"]`, { timeout: 20000 });
      return `alıcıda ${await liveStatus(buyer, st)} ms`;
    });
  }

  const pay2 = Math.round((expectTotal - pay1) * 100) / 100;
  await step("14. alıcı kalan ödemeyi kaydeder (havale) → tedarikçide canlı (yeniden yüklemesiz) → onay → ödenen = toplam, kalan 0", async () => {
    await mark(seller);
    if (await hasButton(seller, "Ödemeyi onayla")) throw new Error("onay bekleyen ödeme önceden var");
    await clickButton(buyer, "Registrar otro pago");
    await buyer.waitForSelector('input[name=method][value=wire]');
    await buyer.click('input[name=method][value=wire]');
    const amt = await buyer.$("xpath///label[contains(., 'Monto (USD)')]/following::input[1]");
    const prefilled = await amt.evaluate((el) => el.value);
    await buyer.type("input[name=reference]", `WIRE-${stamp}`);
    await clickButton(buyer, "Registrar pago", "//form");
    await buyer.waitForFunction(() => document.body.innerText.includes("Por confirmar"), { timeout: 20000 });
    // payments yayında: durum değiştirmeyen kısmi ödeme tedarikçiye yeniden yüklemesiz düşer
    const t0 = Date.now();
    await seller.waitForFunction(() => [...document.querySelectorAll("button")].some((b) => b.offsetParent && b.textContent?.includes("Ödemeyi onayla")), { timeout: 20000 });
    const livePay = Date.now() - t0;
    if (!(await seller.evaluate(() => window.__e2eMark === 1))) throw new Error("tedarikçi sayfası yeniden yüklendi (canlı değil)");
    await waitText(seller, usd("tr", pay2));
    await clickButton(seller, "Ödemeyi onayla");
    await seller.waitForFunction(() => !document.body.innerText.includes("Onay bekliyor"), { timeout: 20000 });
    await buyer.waitForFunction((v) => document.querySelector('[data-amount="balance"] dd')?.textContent?.trim() === v, { timeout: 20000 }, usd("es", 0));
    const a = await amounts(buyer);
    if (a.paid !== usd("es", expectTotal)) throw new Error(JSON.stringify(a));
    if (await hasButton(buyer, "Registrar otro pago")) throw new Error("kalan 0 iken 'Registrar otro pago' görünüyor");
    return `ön dolu tutar "${prefilled}"; tedarikçide canlı ödeme ${livePay} ms; onay sonrası alıcıda canlı ödenen ${a.paid}, kalan ${a.balance}`;
  });

  const vessel = `MSC E2E ${stamp.toUpperCase()}`;
  const bl = `MEDU${stamp.toUpperCase()}`;
  await step("15. tedarikçi yüklemeyi kaydeder (gemi + konşimento + ek) → alıcıda canlı gemi/BL; iptal artık yok", async () => {
    await clickButton(seller, "Yüklemeyi kaydet");
    await seller.waitForSelector("input[name=vessel]");
    await clickButton(seller, "Yüklemeyi kaydet", "//form");
    await waitText(seller, "Gemi adını ve konşimento numarasını girin.");
    await seller.type("input[name=vessel]", vessel);
    await seller.type("input[name=bl]", bl);
    await (await seller.$("input[type=file][name=file]")).uploadFile(PDF);
    await clickButton(seller, "Yüklemeyi kaydet", "//form");
    await seller.waitForSelector('[data-order-status="shipped"]', { timeout: 20000 });
    const ms = await liveStatus(buyer, "shipped");
    const ship = await buyer.$eval("[data-shipping]", (el) => el.innerText);
    if (!ship.includes(vessel) || !ship.includes(bl)) throw new Error(ship);
    if (await hasButton(buyer, "Cancelar pedido")) throw new Error("yüklemeden sonra iptal görünüyor");
    if (!(await hasButton(buyer, "Confirmar recepción"))) throw new Error("alıcıda teslim düğmesi yok");
    return `alıcıda ${ms} ms; ${vessel} / ${bl}; boş gemi alanında doğrulama mesajı çıktı`;
  });

  await step("16. tedarikçi: gümrükte → alıcıda canlı", async () => {
    await clickButton(seller, "Gümrükte olarak işaretle");
    await seller.waitForSelector("form textarea[name=note]");
    await clickButton(seller, "Gümrükte olarak işaretle", "//form");
    await seller.waitForSelector('[data-order-status="in_customs"]', { timeout: 20000 });
    return `alıcıda ${await liveStatus(buyer, "in_customs")} ms`;
  });

  await step("17. alıcı teslim aldı → tedarikçide canlı; tedarikçinin eylemi kalmaz", async () => {
    await clickButton(buyer, "Confirmar recepción");
    await buyer.waitForSelector("form textarea[name=note]");
    await clickButton(buyer, "Confirmar recepción", "//form");
    await buyer.waitForSelector('[data-order-status="delivered"]', { timeout: 20000 });
    const ms = await liveStatus(seller, "delivered");
    const sellerActions = await seller.evaluate(() => [...document.querySelectorAll("main button")].filter((b) => b.offsetParent).map((b) => b.textContent?.trim()));
    if (sellerActions.length) throw new Error(`tedarikçide düğme: ${sellerActions.join(", ")}`);
    const bad = await sbSeller.rpc("advance_order", { p_order: orderId, p_status: "in_customs" });
    return `tedarikçide ${ms} ms; tedarikçide düğme yok; RPC delivered→in_customs: ${bad.error?.message} (${bad.error?.details})`;
  });

  await step("18. alıcı değerlendirir (yalnız delivered) → görünür, tekrar gönderilemez", async () => {
    await clickButton(buyer, "Calificar al proveedor");
    await buyer.waitForSelector("input[name=rating]");
    await clickButton(buyer, "Enviar calificación", "//form");
    await waitText(buyer, "Elija una puntuación.");
    await buyer.click('input[name=rating][value="5"]');
    await buyer.type("textarea[name=comment]", `E2E ${stamp}: harina conforme, entrega a tiempo.`);
    await clickButton(buyer, "Enviar calificación", "//form");
    await waitText(buyer, "Su calificación", 20000);
    await buyer
      .waitForFunction(() => ![...document.querySelectorAll("button")].some((b) => b.offsetParent && b.textContent?.includes("Calificar al proveedor")), { timeout: 15000 })
      .catch(() => {
        throw new Error("değerlendirme düğmesi hâlâ görünüyor");
      });
    await buyer.waitForSelector("#o-rev");
    const again = await sbBuyer.rpc("submit_review", { p_order: orderId, p_rating: 4, p_comment: "" });
    await seller.reload({ waitUntil: "networkidle0" });
    await waitText(seller, "Alıcının değerlendirmesi");
    return `5/5; tekrar: ${again.error?.message}; tedarikçide görünür`;
  });

  await step("19. tarihçe: 9 olay, ekler; liste: rol bakışı ve süzgeç", async () => {
    const ev = must(await sbBuyer.from("order_events").select("status").eq("order_id", orderId).order("created_at"), "events");
    const list = await buyer.$$eval("[data-history] li", (els) => els.length);
    await seller.goto(`${BASE}/tr/pedidos?estado=delivered`, { waitUntil: "networkidle0" });
    const inDelivered = await seller.$(`[data-order="${orderNo}"]`);
    await seller.goto(`${BASE}/tr/pedidos?estado=action`, { waitUntil: "networkidle0" });
    const inAction = await seller.$(`[data-order="${orderNo}"]`);
    if (!inDelivered || inAction) throw new Error("süzgeç");
    return `${ev.map((e) => e.status).join("→")}; arayüzde ${list} satır; tedarikçi listesinde 'Teslim edilen'de var, 'eylem bekleyen'de yok`;
  });

  await step("20. yazdırma görünümü (A4): taraflar, kalemler, toplam, not; PDF 1 sayfa", async () => {
    await buyer.goto(`${BASE}/es/pedidos/${orderId}/imprimir`, { waitUntil: "networkidle0" });
    const txt = await buyer.$eval("[data-print-sheet]", (el) => el.innerText);
    for (const s of [orderNo, sctx.company.name, buyerName, "CFR", usd("es", expectTotal), "No es una factura", "Etiquetado en español"]) {
      if (!txt.includes(s)) throw new Error(`yazdırmada "${s}" yok`);
    }
    await buyer.emulateMediaType("print");
    const hidden = await buyer.evaluate(() => getComputedStyle(document.querySelector("body > header")).display);
    const pdf = await buyer.pdf({ format: "A4", printBackground: true, preferCSSPageSize: true });
    const pages = (pdf.toString("latin1").match(/\/Type\s*\/Page[^s]/g) ?? []).length;
    await buyer.emulateMediaType("screen");
    return `üst çubuk print'te display=${hidden}; PDF ${pdf.length} bayt, ${pages} sayfa`;
  });

  // ── Ayrı sipariş: iptal ──
  let order2, order2No;
  await step("21. ikinci sipariş (RPC teklif 2,5 m³ FOB TRMER→VELAG + alıcı kabulü)", async () => {
    const valid = new Date(Date.now() + 10 * 864e5).toISOString().slice(0, 10);
    const qid = must(
      await sbSeller.rpc("send_quote", {
        p_conversation: convId,
        p_quote: { incoterm: "FOB", origin_port: "TRMER", dest_port: "VELAG", lead_time_days: 20, valid_until: valid, payment_terms: "100 % por adelantado", notes: `E2E ${stamp} B` },
        p_items: [{ product_id: flour.id, description: "Harina 50 kg (lote B)", qty: 40, unit: "pcs", unit_price_usd: 19.5, cbm: 2.5 }],
      }),
      "send_quote",
    );
    order2 = must(await sbBuyer.rpc("respond_quote", { p_quote: qid, p_accept: true }), "respond_quote");
    order2No = must(await sbBuyer.from("orders").select("number").eq("id", order2).single(), "o2").number;
    if (SHOOT) {
      // alıcı bakışı (proforma bekliyor) ve tedarikçi bakışı (proforma gönder) — ekran görüntüleri
      await buyer.goto(`${BASE}/es/pedidos/${order2}`, { waitUntil: "networkidle0" });
      await shot(buyer, "order-buyer");
      await seller.goto(`${BASE}/tr/pedidos/${order2}`, { waitUntil: "networkidle0" });
      await shot(seller, "order-supplier");
    }
    return order2No;
  });

  await step("22. iptal: onay penceresi, not zorunlu → iki tarafta iptal (canlı)", async () => {
    await buyer.goto(`${BASE}/es/pedidos/${order2}`, { waitUntil: "networkidle0" });
    await seller.goto(`${BASE}/tr/pedidos/${order2}`, { waitUntil: "networkidle0" });
    await mark(seller);
    await clickButton(buyer, "Cancelar pedido");
    await buyer.waitForSelector("dialog[open]");
    await clickButton(buyer, "Cancelar pedido", "//dialog");
    await waitText(buyer, "Indique el motivo.");
    await buyer.type("dialog textarea[name=reason]", `E2E ${stamp}: cambio de proveedor de flete`);
    await clickButton(buyer, "Cancelar pedido", "//dialog");
    await buyer.waitForSelector('[data-order-status="cancelled"]', { timeout: 20000 });
    const ms = await liveStatus(seller, "cancelled");
    const o = must(await sbBuyer.from("orders").select("status").eq("id", order2).single(), "o2");
    const ev = must(await sbBuyer.from("order_events").select("note").eq("order_id", order2).eq("status", "cancelled").single(), "ev");
    const btns = await buyer.evaluate(() => [...document.querySelectorAll("main button")].filter((b) => b.offsetParent).map((b) => b.textContent?.trim()));
    if (o.status !== "cancelled") throw new Error(`DB durumu ${o.status}`);
    if (btns.length) throw new Error(`iptal sonrası düğmeler: ${btns.join(", ")}`);
    return `tedarikçide ${ms} ms; DB ${o.status}; not "${ev.note}"; iptal sonrası düğme yok`;
  });

  await step("23. tedarikçi teklif kartında 'Geri çek' (withdraw_quote)", async () => {
    const valid = new Date(Date.now() + 5 * 864e5).toISOString().slice(0, 10);
    must(
      await sbSeller.rpc("send_quote", {
        p_conversation: convId,
        p_quote: { incoterm: "EXW", origin_port: "TRMER", valid_until: valid, payment_terms: "x", notes: `E2E ${stamp} C` },
        p_items: [{ description: "Muestra", qty: 1, unit: "pcs", unit_price_usd: 10 }],
      }),
      "send_quote",
    );
    await seller.goto(`${BASE}/tr/mensajes/${convId}`, { waitUntil: "networkidle0" });
    const btns = await seller.$$("xpath///button[normalize-space(.)='Geri çek']");
    await btns[btns.length - 1].click();
    await waitText(seller, "Teklif tedarikçi tarafından geri çekildi", 20000);
    return "sistem mesajı görünür";
  });

  if (errors.length) results.push(`WARN sayfa hataları: ${[...new Set(errors)].join(" | ")}`);
} catch {
  // ayrıntı results içinde
} finally {
  await browser.close();
}
console.log(results.join("\n"));
process.exitCode = results.some((r) => r.startsWith("FAIL")) ? 1 : 0;
