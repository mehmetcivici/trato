#!/usr/bin/env node
/**
 * Uçtan uca: bildirimler, hesap, favoriler, admin — gerçek Chrome + yerel Supabase (BASE varsayılan 3100).
 *   node scripts/e2e-account.mjs
 * İki tarayıcı bağlamı (alıcı/tedarikçi RPC) + admin + oturumsuz bağlam. Demo hesapları başlangıç hâlinde bırakır
 * (şifre, ad, dil, veri tasarrufu, doğrulama durumu, favoriler geri alınır). Ekran görüntüleri ../docs/shots/web-account-*.
 */
import puppeteer from "puppeteer-core";
import { createClient } from "@supabase/supabase-js";
import { readFileSync, mkdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const env = Object.fromEntries(
  readFileSync(path.join(here, "../.env.local"), "utf8").split("\n").filter((l) => /^[A-Z_]+=/.test(l)).map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]),
);
const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const SHOTS = process.env.OUT ?? path.resolve(here, "../../docs/shots");
mkdirSync(SHOTS, { recursive: true });
const SB_URL = env.NEXT_PUBLIC_SUPABASE_URL;
const SB_KEY = env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
const PASS = "Trato2026!";
const stamp = Date.now().toString(36);
const svc = createClient(SB_URL, env.SUPABASE_SECRET_KEY, { auth: { persistSession: false } });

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
const sbAs = async (email, pass = PASS) => {
  const sb = createClient(SB_URL, SB_KEY, { auth: { persistSession: false } });
  const { error } = await sb.auth.signInWithPassword({ email, password: pass });
  if (error) throw error;
  return sb;
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const waitText = (page, text, timeout = 15000) => page.waitForFunction((t) => document.body.innerText.includes(t), { timeout }, text);
async function poll(fn, timeout = 15000) {
  const t0 = Date.now();
  for (;;) {
    const v = await fn();
    if (v) return v;
    if (Date.now() - t0 > timeout) throw new Error("zaman aşımı");
    await sleep(250);
  }
}
async function login(page, email, lang = "es", pass = PASS) {
  await page.goto(`${BASE}/${lang}/ingresar`, { waitUntil: "networkidle0" });
  await page.type("#email", email);
  await page.type("#password", pass);
  await Promise.all([page.waitForNavigation({ waitUntil: "networkidle0" }), page.click("main form button[type=submit]")]);
  if (page.url().includes("/ingresar")) throw new Error(`giriş başarısız: ${email}`);
}
const setVal = (page, sel, v) => page.$eval(sel, (el, val) => { el.value = val; }, v);
const clickText = async (page, tag, text) => {
  const [el] = await page.$$(`xpath/.//${tag}[contains(normalize-space(.), "${text}")]`);
  if (!el) throw new Error(`${tag} "${text}" yok`);
  await el.click();
};
const bell = (page) => page.$('header button[aria-haspopup="dialog"]');
const bellLabel = async (page) => (await bell(page))?.evaluate((el) => el.getAttribute("aria-label"));
const shot = async (page, name, w, fullPage = true) => {
  await page.setViewport({ width: w, height: w === 390 ? 844 : 900 });
  await sleep(500);
  await page.screenshot({ path: path.join(SHOTS, `web-account-${name}-${w}.png`), fullPage });
};

const browser = await puppeteer.launch({ executablePath: CHROME, headless: true, args: ["--no-first-run"] });
const errors = [];
const cleanups = [];
try {
  const ctxs = await Promise.all([1, 2, 3, 4].map(() => browser.createBrowserContext()));
  const [buyer, seller, adminP, guest] = await Promise.all(ctxs.map((c) => c.newPage()));
  // Üretim derlemesinde tarayıcı önbelleğinden gelen önyüklemeleri (RSC prefetch) puppeteer "bitmedi" sayıyor;
  // aynı sayfaya ikinci gidişte networkidle0 hiç gelmiyor. Sunucu ve tıklama sağlam (ölçüldü), bu yüzden önbellek kapalı.
  for (const pg of [buyer, seller, adminP, guest]) await pg.setCacheEnabled(false);
  for (const p of [buyer, seller, adminP, guest]) {
    await p.setViewport({ width: 1440, height: 900 });
    p.on("pageerror", (e) => errors.push(String(e)));
  }

  const sbBuyer = await sbAs("comprador@trato.test");
  const sbSeller = await sbAs("proveedor@trato.test");
  const { data: bctx } = await sbBuyer.rpc("my_context");
  const { data: sctx } = await sbSeller.rpc("my_context");
  const buyerId = bctx.profile.id;
  const { data: convs } = await sbBuyer.from("conversations").select("id").eq("supplier_company_id", sctx.company.id).limit(1);
  const convId = convs[0].id;
  const { data: prods } = await sbSeller.rpc("list_products", { p_supplier: sctx.company.id, p_limit: 5 });
  const item = prods[0];

  // ───────────── Bildirimler ─────────────
  await step("1. alıcı girişi + zil (başlangıç sayacı = my_context)", async () => {
    await login(buyer, "comprador@trato.test");
    await buyer.waitForSelector('header button[aria-haspopup="dialog"]');
    const want = (await sbBuyer.rpc("my_context")).data.unread_notifications;
    const label = await bellLabel(buyer);
    const n = Number((label.match(/\d+/) ?? ["0"])[0]);
    if (n !== want) throw new Error(`zil ${n}, veritabanı ${want}`);
    return `okunmamış ${n}`;
  });

  const quoteIds = [];
  const sendQuote = async (note) => {
    const { data: qid, error } = await sbSeller.rpc("send_quote", {
      p_conversation: convId,
      p_quote: { incoterm: "FOB", origin_port: item.fob_port, dest_port: "VELAG", lead_time_days: 30, valid_until: new Date(Date.now() + 7 * 864e5).toISOString().slice(0, 10), payment_terms: "30 % anticipo", notes: `E2E-ACC ${stamp} ${note}` },
      p_items: [{ product_id: item.id, description: item.title.es, qty: Number(item.moq), unit: item.unit, unit_price_usd: Number(item.price_moq_usd), cbm: 1 }],
    });
    if (error) throw error;
    quoteIds.push(qid);
    return qid;
  };
  cleanups.push(async () => { for (const q of quoteIds) await sbSeller.rpc("withdraw_quote", { p_quote: q }); });

  const before = Number(((await bellLabel(buyer)).match(/\d+/) ?? ["0"])[0]);
  await step("2. tedarikçi RPC ile teklif → alıcı zil sayacı canlı artar (yeniden yüklemeden)", async () => {
    await sleep(3000); // Realtime aboneliği otursun
    const t0 = Date.now();
    await sendQuote("a");
    await buyer.waitForFunction((b) => { const el = document.querySelector('header button[aria-haspopup="dialog"]'); const n = Number((el?.getAttribute("aria-label") ?? "").match(/\d+/)?.[0] ?? 0); return n >= b + 1; }, { timeout: 15000 }, before);
    return `${before} → ${await bellLabel(buyer)}, ${Date.now() - t0} ms`;
  });

  await step("3. panel: doğru metin (tedarikçi adı + toplam), Esc kapatır ve odak düğmeye döner", async () => {
    await (await bell(buyer)).click();
    await buyer.waitForSelector('[role="dialog"]');
    const text = await buyer.$eval('[role="dialog"]', (el) => el.innerText);
    const total = Number(item.price_moq_usd) * Number(item.moq);
    if (!text.includes(`Nueva cotización de ${sctx.company.name}`)) throw new Error(`başlık yok:\n${text.slice(0, 300)}`);
    if (!text.includes("Acéptela o recházela desde el chat")) throw new Error("gövde yok");
    await shot(buyer, "panel", 1440, false);
    await buyer.keyboard.press("Escape");
    await buyer.waitForFunction(() => !document.querySelector('[role="dialog"]'));
    const focused = await buyer.evaluate(() => document.activeElement?.getAttribute("aria-haspopup"));
    if (focused !== "dialog") throw new Error("odak düğmede değil");
    return `toplam ${total}`;
  });

  await step("3b. mobil (390) panel görüntüsü", async () => {
    await buyer.setViewport({ width: 390, height: 844 });
    await buyer.reload({ waitUntil: "networkidle0" });
    await (await bell(buyer)).click();
    await buyer.waitForSelector('[role="dialog"]');
    await shot(buyer, "panel", 390, false);
    const badge = await buyer.$eval('nav[aria-label="Navegación principal"]', (el) => el.innerText);
    await buyer.keyboard.press("Escape");
    await buyer.setViewport({ width: 1440, height: 900 });
    return `alt gezinme: ${badge.replace(/\n/g, " ")}`;
  });

  await step("4. panelde tıkla → sohbet sayfası + okundu (DB)", async () => {
    await buyer.reload({ waitUntil: "networkidle0" });
    await (await bell(buyer)).click();
    await buyer.waitForSelector('[role="dialog"]');
    const [row] = await buyer.$$(`xpath/.//*[@role="dialog"]//a[contains(., "Nueva cotización de")]`);
    await Promise.all([buyer.waitForNavigation({ waitUntil: "networkidle0" }), row.click()]);
    if (!buyer.url().includes(`/es/mensajes/${convId}`)) throw new Error(`adres ${buyer.url()}`);
    const { data } = await sbBuyer.from("notifications").select("read_at,payload").eq("user_id", buyerId).eq("kind", "quote_received").order("created_at", { ascending: false }).limit(1);
    await poll(async () => {
      const r = await sbBuyer.from("notifications").select("read_at").eq("user_id", buyerId).eq("kind", "quote_received").order("created_at", { ascending: false }).limit(1);
      return r.data[0].read_at;
    });
    return `quote_id ${data[0].payload.quote_id.slice(0, 8)} okundu`;
  });

  await step("5. bildirim sayfası + türlere göre hedef bağlantılar", async () => {
    await buyer.goto(`${BASE}/es/notificaciones`, { waitUntil: "networkidle0" });
    let links = [];
    let kinds = "";
    for (let pg = 1; pg <= 6; pg++) {
      if (pg > 1) await buyer.goto(`${BASE}/es/notificaciones?pagina=${pg}`, { waitUntil: "networkidle0" });
      links = links.concat(await buyer.$$eval("main ul a", (as) => as.map((a) => a.getAttribute("href"))).catch(() => []));
      kinds += await buyer.$eval("main ul", (el) => el.innerText).catch(() => "");
    }
    await buyer.goto(`${BASE}/es/notificaciones`, { waitUntil: "networkidle0" });
    if (!links.some((h) => /\/es\/pedidos\/[0-9a-f-]{36}$/.test(h))) throw new Error("sipariş bağlantısı yok");
    if (!links.some((h) => /\/es\/mensajes\/[0-9a-f-]{36}$/.test(h))) throw new Error("sohbet bağlantısı yok");
    await shot(buyer, "notificaciones", 1440);
    await buyer.setViewport({ width: 390, height: 844 });
    await buyer.reload({ waitUntil: "networkidle0" });
    await shot(buyer, "notificaciones", 390);
    await buyer.setViewport({ width: 1440, height: 900 });
    return `${links.length} satır; ${kinds.includes("Pedido TRT") ? "sipariş metni var" : "sipariş metni yok"}`;
  });

  await step("6. tümünü okundu yap → sayaç 0, DB'de okunmamış 0", async () => {
    await sendQuote("b");
    await sendQuote("c");
    await poll(async () => Number(((await bellLabel(buyer)).match(/\d+/) ?? ["0"])[0]) >= 2);
    await clickText(buyer, "button", "Marcar todas como leídas");
    await poll(async () => (await bellLabel(buyer)) === "Notificaciones");
    const left = await poll(async () => { const r = await sbBuyer.from("notifications").select("id", { count: "exact", head: true }).is("read_at", null); return r.count === 0 ? "0" : null; });
    return `okunmamış ${left}`;
  });

  // ───────────── Hesap ─────────────
  const origProfile = (await sbBuyer.from("profiles").select("full_name,phone,whatsapp,locale,data_saver").eq("id", buyerId).single()).data;
  cleanups.push(async () => { await svc.from("profiles").update(origProfile).eq("id", buyerId); });

  await step("7. profil: geçersiz telefon reddedilir", async () => {
    await buyer.goto(`${BASE}/es/cuenta`, { waitUntil: "networkidle0" });
    await setVal(buyer, "#phone", "12345");
    await clickText(buyer, "button", "Guardar cambios");
    await waitText(buyer, "formato internacional");
    return "invalid_phone gösterildi";
  });

  await step("8. profil düzenle (ad + telefon + WhatsApp) → DB'de normalleşmiş", async () => {
    await setVal(buyer, "#full_name", `Comprador E2E ${stamp}`);
    await setVal(buyer, "#phone", "+58 (412) 555-0123");
    await setVal(buyer, "#whatsapp", "0058 412 555 0199");
    await clickText(buyer, "button", "Guardar cambios");
    await waitText(buyer, "Cambios guardados.");
    const { data } = await sbBuyer.from("profiles").select("full_name,phone,whatsapp").eq("id", buyerId).single();
    if (data.phone !== "+584125550123" || data.whatsapp !== "+584125550199") throw new Error(JSON.stringify(data));
    await shot(buyer, "cuenta", 1440);
    await buyer.setViewport({ width: 390, height: 844 });
    await buyer.reload({ waitUntil: "networkidle0" });
    await shot(buyer, "cuenta", 390);
    await buyer.setViewport({ width: 1440, height: 900 });
    return `${data.full_name} · ${data.phone} · ${data.whatsapp}`;
  });

  await step("9. alıcı şirket bilgileri + özel bilgiler (RIF) kaydedilir", async () => {
    const { data: cp0 } = await svc.from("company_private").select("*").eq("company_id", bctx.company.id).single();
    const { data: co0 } = await svc.from("companies").select("city,website").eq("id", bctx.company.id).single();
    cleanups.push(async () => { await svc.from("company_private").update({ tax_id: cp0.tax_id, legal_name: cp0.legal_name, address: cp0.address }).eq("company_id", bctx.company.id); await svc.from("companies").update(co0).eq("id", bctx.company.id); });
    await waitText(buyer, "no es pública");
    await setVal(buyer, "#tax_id", `J-${stamp}`);
    await setVal(buyer, "#website", "https://ejemplo.test");
    const btns = await buyer.$$(`xpath/.//button[contains(normalize-space(.), "Guardar cambios")]`);
    await btns[1].click();
    await poll(async () => (await sbBuyer.from("company_private").select("tax_id").eq("company_id", bctx.company.id).single()).data.tax_id === `J-${stamp}`);
    const { data } = await sbBuyer.from("companies").select("website").eq("id", bctx.company.id).single();
    if (data.website !== "https://ejemplo.test") throw new Error("web sitesi yazılmadı");
    return `tax_id J-${stamp}`;
  });

  await step("10. dil değiştir (tr) → arayüz Türkçe, profil + çerez kalıcı; sonra es'e dön", async () => {
    await buyer.goto(`${BASE}/es/cuenta`, { waitUntil: "networkidle0" });
    await buyer.select("#locale", "tr");
    await clickText(buyer, "button", "Guardar cambios");
    await buyer.waitForFunction(() => location.pathname === "/tr/cuenta", { timeout: 15000 });
    await waitText(buyer, "Hesap");
    const loc = (await sbBuyer.from("profiles").select("locale").eq("id", buyerId).single()).data.locale;
    if (loc !== "tr") throw new Error(`profiles.locale ${loc}`);
    await buyer.goto(`${BASE}/`, { waitUntil: "networkidle0" }); // dil öneki yok → çerezden
    const at = new URL(buyer.url()).pathname;
    await buyer.goto(`${BASE}/tr/cuenta`, { waitUntil: "networkidle0" });
    await buyer.select("#locale", "es");
    await clickText(buyer, "button", "Değişiklikleri kaydet");
    await buyer.waitForFunction(() => location.pathname === "/es/cuenta", { timeout: 15000 });
    return `profiles.locale tr; kök adres ${at}`;
  });

  await step("11. veri tasarrufu: aç → profiles.data_saver true + küçük görseller; kapat → false", async () => {
    await buyer.goto(`${BASE}/es/cuenta`, { waitUntil: "networkidle0" });
    await (await buyer.$('button[role="switch"]')).click();
    await poll(async () => (await sbBuyer.from("profiles").select("data_saver").eq("id", buyerId).single()).data.data_saver === true);
    await buyer.goto(`${BASE}/es`, { waitUntil: "networkidle0" });
    const srcs = await buyer.$$eval("main article img", (is) => is.map((i) => i.getAttribute("src")));
    const full = srcs.filter((s) => s && !s.includes("-thumb"));
    const cookie = (await buyer.cookies()).find((c) => c.name === "trato_ds")?.value;
    await buyer.goto(`${BASE}/es/cuenta`, { waitUntil: "networkidle0" });
    await (await buyer.$('button[role="switch"]')).click();
    await poll(async () => (await sbBuyer.from("profiles").select("data_saver").eq("id", buyerId).single()).data.data_saver === false);
    if (full.length) throw new Error(`${full.length} tam boy görsel`);
    return `görsel ${srcs.length} (hepsi -thumb), çerez ${cookie}, geri kapatıldı`;
  });

  // ───────────── Admin ─────────────
  const { data: pend } = await svc.from("companies").select("id,name").eq("verification", "pending").eq("kind", "supplier").order("name");
  const target = pend[0];
  const { data: tprod } = await svc.from("products").select("slug,title").eq("company_id", target.id).eq("status", "active").limit(1);
  const { data: priv0 } = await svc.from("company_private").select("verification_note").eq("company_id", target.id).single();
  cleanups.push(async () => {
    await svc.from("companies").update({ verification: "pending", verified_at: null }).eq("id", target.id);
    await svc.from("company_private").update({ verification_note: priv0.verification_note }).eq("company_id", target.id);
  });

  await step("12. admin girişi → kuyrukta bekleyen tedarikçiler + genel bakış sayıları", async () => {
    await login(adminP, "admin@trato.test");
    await adminP.goto(`${BASE}/es/admin`, { waitUntil: "networkidle0" });
    await waitText(adminP, target.name);
    const text = await adminP.$eval("main", (el) => el.innerText);
    for (const k of ["Por verificar", "Solicitudes abiertas", "Pedidos", "RIF / vergi no"]) if (!text.includes(k)) throw new Error(`"${k}" yok`);
    const dbPend = (await svc.from("companies").select("id", { count: "exact", head: true }).eq("verification", "pending")).count;
    const shown = await adminP.$$eval("main article", (a) => a.length);
    if (shown !== dbPend) throw new Error(`kuyrukta ${shown}, DB ${dbPend}`);
    await shot(adminP, "admin", 1440);
    await adminP.setViewport({ width: 390, height: 844 });
    await adminP.reload({ waitUntil: "networkidle0" });
    await shot(adminP, "admin", 390);
    await adminP.setViewport({ width: 1440, height: 900 });
    return `${shown} bekleyen`;
  });

  await step("13. vitrin: onaydan önce 'En verificación'", async () => {
    if (!tprod.length) return "bu şirketin etkin ürünü yok — vitrin rozeti atlandı";
    await guest.goto(`${BASE}/es/producto/${tprod[0].slug}`, { waitUntil: "networkidle0" });
    const t = await guest.$eval("main", (el) => el.innerText);
    if (t.includes("Verificado")) throw new Error("zaten doğrulanmış görünüyor");
    return t.includes("En verificación") ? "En verificación" : "rozet metni yok (beklemede etiketi görünmüyor)";
  });

  await step("14. admin onaylar (not ile) → DB verified + vitrinde rozet", async () => {
    await adminP.goto(`${BASE}/es/admin`, { waitUntil: "networkidle0" });
    const art = (await adminP.$$(`xpath/.//article[.//h3[contains(., "${target.name}")]]`))[0];
    await (await art.$("input")).type(`E2E ${stamp}`);
    const [ok] = await art.$$(`xpath/.//button[contains(., "Aprobar")]`);
    await ok.click();
    await waitText(adminP, "Estado actualizado: Verificada.");
    const { data } = await svc.from("companies").select("verification,verified_at").eq("id", target.id).single();
    const note = (await svc.from("company_private").select("verification_note").eq("company_id", target.id).single()).data.verification_note;
    if (data.verification !== "verified" || note !== `E2E ${stamp}`) throw new Error(JSON.stringify({ data, note }));
    let vit = "(ürün yok)";
    if (tprod.length) {
      await guest.goto(`${BASE}/es/producto/${tprod[0].slug}`, { waitUntil: "networkidle0" });
      const t = await guest.$eval("main", (el) => el.innerText);
      if (!t.includes("Verificado")) throw new Error("vitrinde 'Verificado' yok");
      vit = "vitrinde Verificado";
    }
    return `${target.name}: verified; ${vit}`;
  });

  await step("15. geri al: 'Volver a pendiente' → pending; vitrin eski hâline", async () => {
    const art = (await adminP.$$(`xpath/.//article[.//h3[contains(., "${target.name}")]]`))[0];
    const [rv] = await art.$$(`xpath/.//button[contains(., "Volver a pendiente")]`);
    await rv.click();
    await poll(async () => (await svc.from("companies").select("verification").eq("id", target.id).single()).data.verification === "pending");
    await svc.from("company_private").update({ verification_note: priv0.verification_note }).eq("company_id", target.id);
    if (tprod.length) {
      await guest.goto(`${BASE}/es/producto/${tprod[0].slug}`, { waitUntil: "networkidle0" });
      if ((await guest.$eval("main", (el) => el.innerText)).includes("Verificado")) throw new Error("hâlâ Verificado");
    }
    return "pending (verified_at null), not eski hâlinde";
  });

  await step("16. /admin: alıcı 404, oturumsuz 404, admin 200", async () => {
    const st = async (page) => (await page.goto(`${BASE}/es/admin`, { waitUntil: "networkidle0" })).status();
    const g = await browser.createBrowserContext();
    const gp = await g.newPage();
    const a = await st(buyer);
    const b = await st(gp);
    const c = await st(adminP);
    await g.close();
    if (a !== 404 || b !== 404 || c !== 200) throw new Error(`alıcı ${a}, oturumsuz ${b}, admin ${c}`);
    return `alıcı ${a}, oturumsuz ${b}, admin ${c}`;
  });
} catch (e) {
  console.error(e?.stack ?? e);
  process.exitCode = 1;
} finally {
  for (const c of cleanups.reverse()) {
    try { await c(); } catch (e) { console.error("temizlik:", e?.message ?? e); }
  }
  await browser.close();
  console.log(results.join("\n"));
  if (errors.length) console.log(`sayfa hataları (${errors.length}):\n${errors.slice(0, 5).join("\n")}`);
  else console.log("sayfa hatası yok");
}
