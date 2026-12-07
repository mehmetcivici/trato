#!/usr/bin/env node
/**
 * Uçtan uca test — gerçek Chrome (puppeteer-core) + yerel Supabase. node scripts/e2e.mjs
 * Ön koşul: dev sunucu (BASE, varsayılan http://localhost:3100) ve `supabase start`; .env.local.
 *
 * Akış: comprador girişi → arama → ürün → hesaplayıcı (RPC ile aynı sayı) → Contactar → mesaj;
 * ikinci tarayıcı bağlamında proveedor → mesaj canlı düşer → yanıt → alıcıda canlı; tedarikçi RPC ile
 * teklif gönderir (teklif formu sonraki dalgada) → alıcı arayüzden kabul eder → sipariş;
 * /api/translate 503 yolu; yeni hesap kaydı + onboarding (benzersiz e-posta).
 * Veritabanına kayıt bırakır (konuşma, mesaj, teklif, sipariş, kullanıcı); `db reset` gerekmez.
 */
import puppeteer from "puppeteer-core";
import { createClient } from "@supabase/supabase-js";
import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const env = Object.fromEntries(
  readFileSync(path.join(here, "../.env.local"), "utf8")
    .split("\n")
    .filter((l) => /^[A-Z_]+=/.test(l))
    .map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]),
);
const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const SB_URL = env.NEXT_PUBLIC_SUPABASE_URL;
const SB_KEY = env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
const PASS = "Trato2026!";
const stamp = Date.now().toString(36);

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
const usd = (n) => `$${new Intl.NumberFormat("es-VE", { minimumFractionDigits: 2, maximumFractionDigits: n < 1 ? 3 : 2, useGrouping: "always" }).format(n)}`;
const sbAs = async (email) => {
  const sb = createClient(SB_URL, SB_KEY, { auth: { persistSession: false } });
  const { error } = await sb.auth.signInWithPassword({ email, password: PASS });
  if (error) throw error;
  return sb;
};

async function login(page, email, lang = "es") {
  await page.goto(`${BASE}/${lang}/ingresar`, { waitUntil: "networkidle0" });
  await page.type("#email", email);
  await page.type("#password", PASS);
  await Promise.all([page.waitForNavigation({ waitUntil: "networkidle0" }), page.click("main form button[type=submit]")]);
  if (page.url().includes("/ingresar")) throw new Error(`giriş başarısız: ${email}`);
}
const waitText = (page, text, timeout = 15000) =>
  page.waitForFunction((t) => document.body.innerText.includes(t), { timeout }, text);

const browser = await puppeteer.launch({ executablePath: CHROME, headless: true, args: ["--no-first-run"] });
const errors = [];
try {
  const buyerCtx = await browser.createBrowserContext();
  const sellerCtx = await browser.createBrowserContext();
  const buyer = await buyerCtx.newPage();
  const seller = await sellerCtx.newPage();
  // Üretim derlemesinde önbellekten gelen RSC önyüklemelerini puppeteer "bitmedi" sayıyor (networkidle0 gelmez); önbellek kapalı.
  for (const pg of [buyer, seller]) await pg.setCacheEnabled(false);
  for (const p of [buyer, seller]) {
    await p.setViewport({ width: 1440, height: 900 });
    p.on("pageerror", (e) => errors.push(String(e)));
  }

  // Tedarikçinin (proveedor@) bir ürünü — arama terimi buradan
  const sbSeller = await sbAs("proveedor@trato.test");
  const { data: sctx } = await sbSeller.rpc("my_context");
  const { data: sp } = await sbSeller.rpc("list_products", { p_supplier: sctx.company.id, p_limit: 50 });
  const target = sp.find((p) => p.freight_included) ?? sp[0];
  const term = target.title.es.split(/\s+/)[0];

  await step("1. comprador girişi", async () => {
    await login(buyer, "comprador@trato.test");
    await waitText(buyer, "Comprador");
    return buyer.url();
  });

  await step("2. arama", async () => {
    await buyer.type("#q-top", term);
    await Promise.all([buyer.waitForNavigation({ waitUntil: "networkidle0" }), buyer.keyboard.press("Enter")]);
    const found = await buyer.$(`a[href="/es/producto/${target.slug}"]`);
    if (!found) throw new Error(`"${term}" aramasında ${target.slug} yok`);
    return `"${term}" → ${target.slug}`;
  });

  let productId;
  await step("3. ürün sayfası", async () => {
    await Promise.all([buyer.waitForNavigation({ waitUntil: "networkidle0" }), buyer.click(`a[href="/es/producto/${target.slug}"]`)]);
    await waitText(buyer, target.title.es);
    productId = await buyer.$eval('input[name="product"]', (el) => el.value);
    return productId;
  });

  await step("4. hesaplayıcı = estimate_landed_cost", async () => {
    const qty = Math.round(Number(target.moq) * 3);
    const input = await buyer.$("section[aria-labelledby=p-calc] input");
    await input.evaluate((el) => el.select());
    await input.type(String(qty));
    await new Promise((r) => setTimeout(r, 1600));
    const { data: rpc, error } = await sbSeller.rpc("estimate_landed_cost", { p_product: productId, p_qty: qty, p_dest_port: "VELAG" });
    if (error) throw error;
    const text = await buyer.$eval("section[aria-labelledby=p-calc]", (el) => el.innerText);
    const want = usd(Number(rpc.total_usd));
    if (!text.includes(want)) throw new Error(`arayüzde ${want} yok`);
    const perUnit = usd(Number(rpc.per_unit_usd));
    if (!text.includes(perUnit)) throw new Error(`birim ${perUnit} yok`);
    return `qty ${qty}: toplam ${want}, birim ≈ ${perUnit}, vergi dayanağı ${rpc.duty_basis}, navlun güveni ${rpc.freight_confidence}`;
  });

  let convId;
  await step("5. Contactar → start_conversation + ürün iliştirme", async () => {
    await Promise.all([
      buyer.waitForNavigation({ waitUntil: "networkidle0" }),
      buyer.$$("xpath/.//button[contains(., 'Contactar al proveedor')]").then(([b]) => b.click()),
    ]);
    const m = buyer.url().match(/\/mensajes\/([0-9a-f-]{36})\?producto=/);
    if (!m) throw new Error(`beklenmeyen adres ${buyer.url()}`);
    convId = m[1];
    await waitText(buyer, target.title.es);
    return convId;
  });

  const msg1 = `E2E ${stamp} — ¿Tienen disponibilidad para enero?`;
  await step("6. mesaj gönder (ürün kartıyla)", async () => {
    await buyer.type("#composer", msg1);
    await buyer.keyboard.press("Enter");
    await waitText(buyer, msg1);
    await buyer.waitForFunction(() => !document.body.innerText.includes("Enviando…"), { timeout: 15000 });
    return "gönderildi";
  });

  await step("7. proveedor girişi (ikinci bağlam) → konuşma", async () => {
    await login(seller, "proveedor@trato.test", "tr");
    await seller.goto(`${BASE}/tr/mensajes/${convId}`, { waitUntil: "networkidle0" });
    await waitText(seller, msg1);
    return "alıcı mesajı görünüyor";
  });

  const msg2 = `E2E ${stamp} — canlı mensaje 2`;
  await step("8. alıcı yazar → tedarikçide canlı düşer (yeniden yüklemeden)", async () => {
    await new Promise((r) => setTimeout(r, 1500)); // Realtime aboneliği otursun
    await buyer.type("#composer", msg2);
    await buyer.keyboard.press("Enter");
    const t0 = Date.now();
    await waitText(seller, msg2, 20000);
    return `${Date.now() - t0} ms`;
  });

  const reply = `E2E ${stamp} — Evet, ocak ayında 2 parti hazır olur.`;
  await step("9. tedarikçi yanıtlar → alıcıda canlı", async () => {
    await seller.type("#composer", reply);
    await seller.keyboard.press("Enter");
    const t0 = Date.now();
    await waitText(buyer, reply, 20000);
    return `${Date.now() - t0} ms`;
  });

  const offlineMsg = `E2E ${stamp} — escrito sin conexión`;
  await step("9b. çevrimdışı kuyruk → bağlantı gelince aynı client_id ile tek kez gönderilir", async () => {
    await buyer.setOfflineMode(true);
    await buyer.type("#composer", offlineMsg);
    await buyer.keyboard.press("Enter");
    await waitText(buyer, "En cola · se enviará al reconectar");
    const queued = await buyer.evaluate(() => JSON.parse(localStorage.getItem("trato_outbox_v1") ?? "[]").length);
    await buyer.setOfflineMode(false);
    await buyer.waitForFunction(() => !document.body.innerText.includes("En cola"), { timeout: 20000 });
    await waitText(seller, offlineMsg, 20000);
    const sbB = await sbAs("comprador@trato.test");
    const { data: rows } = await sbB.from("messages").select("id, client_id").eq("conversation_id", convId).eq("body", offlineMsg);
    if (rows?.length !== 1) throw new Error(`veritabanında ${rows?.length} satır`);
    const left = await buyer.evaluate(() => JSON.parse(localStorage.getItem("trato_outbox_v1") ?? "[]").length);
    return `kuyrukta ${queued} → gönderildi, DB'de 1 satır, kuyruk ${left}`;
  });

  await step("10. /api/translate → 503 translation_unavailable (anahtar yok)", async () => {
    const res = await buyer.evaluate(async () => {
      const r = await fetch("/api/translate", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ message_id: "00000000-0000-0000-0000-000000000000" }) });
      return { status: r.status, body: await r.json() };
    });
    if (res.status !== 503 || res.body.error !== "translation_unavailable") throw new Error(JSON.stringify(res));
    const anon = await fetch(`${BASE}/api/translate`, { method: "POST", body: "{}" });
    if (anon.status !== 401) throw new Error(`oturumsuz ${anon.status}`);
    return "oturumlu 503, oturumsuz 401";
  });

  await step("11. teklif (tedarikçi RPC) → alıcı kabul eder → sipariş", async () => {
    const { data: qid, error } = await sbSeller.rpc("send_quote", {
      p_conversation: convId,
      p_quote: { incoterm: "FOB", origin_port: target.fob_port, dest_port: "VELAG", lead_time_days: 30, valid_until: new Date(Date.now() + 7 * 864e5).toISOString().slice(0, 10), payment_terms: "30 % anticipo, 70 % contra BL", notes: `E2E ${stamp}` },
      p_items: [{ product_id: target.id, description: target.title.es, qty: Number(target.moq), unit: target.unit, unit_price_usd: Number(target.price_moq_usd), cbm: 1 }],
    });
    if (error) throw error;
    const count = (pg) => pg.evaluate(() => (document.body.innerText.match(/Cotización aceptada · pedido/g) ?? []).length);
    const before = await count(buyer);
    await buyer.waitForFunction(() => [...document.querySelectorAll("button")].some((b) => b.textContent?.includes("Aceptar cotización")), { timeout: 20000 });
    const buttons = await buyer.$$("xpath/.//button[contains(., 'Aceptar cotización')]");
    await buttons[buttons.length - 1].click();
    await buyer.waitForFunction(
      (n) => (document.body.innerText.match(/Cotización aceptada · pedido TRT-\d{2}-\d{6} creado/g) ?? []).length > n,
      { timeout: 20000 },
      before,
    );
    const order = await buyer.evaluate(() => [...document.body.innerText.matchAll(/Cotización aceptada · pedido (TRT-\d{2}-\d{6})/g)].pop()?.[1]);
    await waitText(seller, order, 20000);
    return `teklif ${qid.slice(0, 8)} → sipariş ${order} (tedarikçide canlı sistem mesajı)`;
  });

  await step("12. yeni hesap + onboarding", async () => {
    const ctx = await browser.createBrowserContext();
    const p = await ctx.newPage();
    p.on("pageerror", (e) => errors.push(String(e)));
    await p.setViewport({ width: 1440, height: 900 });
    const email = `e2e-${stamp}@trato.test`;
    await p.goto(`${BASE}/es/registro`, { waitUntil: "networkidle0" });
    await p.click('input[name="role"][value="buyer"]');
    await p.type("#email", email);
    await p.type("#password", "E2e-Trato-2026");
    await Promise.all([p.waitForNavigation({ waitUntil: "networkidle0" }), p.click("main form button[type=submit]")]);
    if (!p.url().includes("/registro/completar")) throw new Error(`kayıt sonrası ${p.url()}`);
    await p.waitForSelector("#full_name", { timeout: 20000 });
    await p.type("#full_name", "Prueba E2E");
    await p.type("#company_name", `Importadora E2E ${stamp}, C.A.`);
    await p.select("#region", "Lara");
    await p.type("#city", "Barquisimeto");
    await p.type("#phone", "+58 251 555 0101");
    await Promise.all([p.waitForNavigation({ waitUntil: "networkidle0" }), p.click("main form button[type=submit]")]);
    await waitText(p, `Importadora E2E ${stamp}`);
    await p.goto(`${BASE}/es/mensajes`, { waitUntil: "networkidle0" });
    if (p.url().includes("ingresar") || p.url().includes("registro")) throw new Error(`korunan sayfa ${p.url()}`);
    await ctx.close();
    return email;
  });

  await step("13. çıkış + korunan sayfa girişe yönlenir (dönüş adresi korunur)", async () => {
    await buyer.goto(`${BASE}/es/cuenta`, { waitUntil: "networkidle0" });
    await Promise.all([buyer.waitForNavigation({ waitUntil: "networkidle0" }), buyer.click("xpath/.//button[contains(., 'Cerrar sesión')]")]);
    await buyer.goto(`${BASE}/es/pedidos`, { waitUntil: "networkidle0" });
    if (!buyer.url().includes("/es/ingresar?next=%2Fes%2Fpedidos")) throw new Error(buyer.url());
    return buyer.url().replace(BASE, "");
  });

  if (errors.length) results.push(`WARN sayfa hataları: ${errors.join(" | ")}`);
} catch {
  // ayrıntı results içinde
} finally {
  await browser.close();
}
console.log(results.join("\n"));
process.exitCode = results.some((r) => r.startsWith("FAIL")) ? 1 : 0;
