#!/usr/bin/env node
/**
 * Tedarikçi paneli uçtan uca testi — gerçek Chrome (puppeteer-core) + yerel Supabase.
 *   node scripts/e2e-supplier.mjs            (BASE varsayılan http://localhost:3100)
 *
 * Akış: proveedor girişi → yeni ürün (sunucu doğrulaması, canlı kademe/GTİP/40HC sığma ipuçları, 3 kademe,
 * paketleme, 2 görsel — tarayıcıda küçültülüp yüklenir) → taslak → indirilmiş maliyet önizlemesi → yayınla →
 * oturumsuz pazarda arama + ürün sayfası (görseller, kademeler, maliyet) → fiyat düzenle → duraklat → pazarda
 * yok → şirket profili (sertifika, hakkında, logo) → vitrinde görünür → alıcı /proveedor/productos'a giremez →
 * başka tedarikçinin ürün düzenleme adresi açılmaz → oturumsuz yönlendirme → test ürünü silinir (+ depo).
 * Sonunda şirket profili eski hâline döndürülür. Veritabanında kalıcı kayıt bırakmaz.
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
// 127.0.0.1 değil: Next 16 dev, izinli olmayan kökenden /_next kaynaklarını engelliyor → hidrasyon yok
const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const SB_URL = env.NEXT_PUBLIC_SUPABASE_URL;
const SB_KEY = env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
const PASS = "Trato2026!";
const stamp = Date.now().toString(36);
const IMG_DIR = path.resolve(here, "../../seed/images/products");
const IMAGES = ["caja-plastica-apilable-60l-1.jpg", "caja-plastica-apilable-60l-2.jpg"].map((f) => path.join(IMG_DIR, f));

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
const assert = (c, m) => {
  if (!c) throw new Error(m);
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
const waitText = (page, text, timeout = 15000) => page.waitForFunction((t) => document.body.innerText.includes(t), { timeout }, text);
/** Denetimli girdiye yaz: önce temizle. */
async function setInput(page, selector, value) {
  const el = typeof selector === "string" ? await page.$(selector) : selector;
  assert(el, `girdi yok: ${selector}`);
  await el.evaluate((x) => {
    x.scrollIntoView({ block: "center" });
    x.focus();
    x.select?.();
  });
  await page.keyboard.press("Backspace");
  if (value !== "") await el.type(value);
}
const goto = (page, url) => page.goto(BASE + url, { waitUntil: "networkidle0", timeout: 60000 });
/** Sunucu eylemi yönlendirmesi istemci tarafında olur: adresi bekle. */
const waitUrl = (page, re, timeout = 20000) => page.waitForFunction((s) => new RegExp(s).test(location.pathname + location.search), { timeout }, re.source);

const browser = await puppeteer.launch({ executablePath: CHROME, headless: true, args: ["--no-first-run"] });
const errors = [];
const sbSeller = await sbAs("proveedor@trato.test");
const { data: sctx } = await sbSeller.rpc("my_context");
const companyId = sctx.company.id;
const companySlug = sctx.company.slug;
const { data: companyBefore } = await sbSeller.from("companies").select("about,certifications,logo_path").eq("id", companyId).single();
let productId = null;
let productSlug = null;
let imagePaths = [];
let logoPath = null;

try {
  const sellerCtx = await browser.createBrowserContext();
  const anonCtx = await browser.createBrowserContext();
  const buyerCtx = await browser.createBrowserContext();
  const seller = await sellerCtx.newPage();
  const anon = await anonCtx.newPage();
  const buyer = await buyerCtx.newPage();
  // Üretim derlemesinde önbellekten gelen RSC önyüklemelerini puppeteer "bitmedi" sayıyor (networkidle0 gelmez); önbellek kapalı.
  for (const pg of [seller, anon, buyer]) await pg.setCacheEnabled(false);
  for (const p of [seller, anon, buyer]) {
    await p.setViewport({ width: 1440, height: 900 });
    p.on("pageerror", (e) => errors.push(String(e)));
    p.on("dialog", (d) => d.accept());
  }

  await step("1. proveedor girişi → Ürünlerim", async () => {
    await login(seller, "proveedor@trato.test", "tr");
    await goto(seller, "/tr/proveedor/productos");
    await waitText(seller, "Yeni ürün");
    const n = await seller.$$eval("[data-testid=my-products-table] tbody tr", (r) => r.length);
    return `${n} ürün satırı`;
  });

  await step("2. sunucu doğrulaması alan düzeyinde (başlık boş, kategori yok)", async () => {
    await goto(seller, "/tr/proveedor/productos/nuevo");
    await setInput(seller, "#moq", "1000");
    await seller.click('button[name=intent][value=draft]');
    await seller.waitForSelector("#title-tr-error", { timeout: 15000 });
    const t = await seller.$eval("#title-tr-error", (e) => e.textContent);
    const c = await seller.$eval("#category-error", (e) => e.textContent);
    assert(seller.url().endsWith("/nuevo"), "yönlendirme olmamalıydı");
    return `başlık: "${t}", kategori: "${c}"`;
  });

  await step("3. form: başlık tr+es, GTİP → vergi, kademeler (canlı kural), paketleme → 40HC", async () => {
    await setInput(seller, "#title-tr", `E2E istiflenebilir plastik kasa 60 L ${stamp}`);
    await setInput(seller, "#desc-tr", "Polipropilen, gıdaya uygun, 600×400×320 mm.");
    await seller.$eval('[role=tab][id$="-tab-es"]', (e) => e.click());
    await setInput(seller, "#title-es", `Caja plástica apilable 60 L E2E ${stamp}`);
    await seller.waitForSelector("[data-testid=missing-translation]", { timeout: 5000 }).catch(async () => {
      throw new Error(`çeviri uyarısı yok; tr="${await seller.$eval("#title-tr", (e) => e.value)}" es="${await seller.$eval("#title-es", (e) => e.value)}"`);
    });
    const miss = await seller.$eval("[data-testid=missing-translation]", (e) => e.textContent);
    assert(/EN/.test(miss) && !/ES,/.test(miss), `çeviri uyarısı beklenmedik: ${miss}`);
    const cat = await seller.$$eval("#category option", (o) => o.find((x) => /Ambalaj/.test(x.textContent))?.value);
    await seller.select("#category", cat);
    await setInput(seller, "#hs", "3923.10");
    await seller.waitForFunction(() => /3923/.test(document.querySelector("[data-testid=duty-line]")?.textContent ?? ""), { timeout: 10000 });
    const duty = await seller.$eval("[data-testid=duty-line]", (e) => e.innerText.split("\n")[0]);
    await setInput(seller, "#lead", "20");
    // kademeler: ilk satır MOQ'yu izler; sonra iki satır ekle, önce hatalı fiyat (artan) → canlı uyarı
    const q0 = await seller.$eval('input[name=tier_qty]', (e) => e.value);
    assert(q0 === "1000", `ilk kademe MOQ'yu izlemedi: ${q0}`);
    await setInput(seller, (await seller.$$("input[name=tier_price]"))[0], "2,40");
    const addTier = async () => {
      const [b] = await seller.$$("xpath/.//button[contains(., 'Kademe ekle')]");
      await b.evaluate((x) => x.click());
    };
    await addTier();
    await setInput(seller, (await seller.$$("input[name=tier_qty]"))[1], "5000");
    await setInput(seller, (await seller.$$("input[name=tier_price]"))[1], "2,60");
    await waitText(seller, "Önceki kademenin fiyatından düşük olmalı");
    await setInput(seller, (await seller.$$("input[name=tier_price]"))[1], "2,10");
    await addTier();
    await setInput(seller, (await seller.$$("input[name=tier_qty]"))[2], "20000");
    await setInput(seller, (await seller.$$("input[name=tier_price]"))[2], "1,85");
    const issues = await seller.$$eval("[data-tier-row] [role=alert], p[role=alert]", (e) => e.map((x) => x.textContent).filter((x) => /kademe/i.test(x)));
    assert(issues.length === 0, `kademe uyarısı kaldı: ${issues}`);
    await setInput(seller, "#upc", "10");
    await setInput(seller, "#carton_cbm", "0,078");
    await setInput(seller, "#carton_kg", "19");
    const fit = await seller.$eval("[data-testid=container-fit]", (e) => e.innerText.replace(/\s+/g, " "));
    // 68 / 0,078 = 871 koli (hacim); 26.500 / 19 = 1.394 → hacim sınırlar; 871 × 10 = 8.710 adet
    assert(/871 koli/.test(fit) && /8\.710 adet/.test(fit), `40HC hesabı beklenmedik: ${fit}`);
    return `vergi: "${duty}" · ${fit}`;
  });

  await step("4. iki görsel: tarayıcıda küçült + catalog/<company_id>/ yükle", async () => {
    const input = await seller.$("[data-testid=image-input]");
    await input.uploadFile(...IMAGES);
    await seller.waitForFunction(() => document.querySelectorAll("[data-image-path]:not([data-image-path=''])").length === 2, { timeout: 60000 });
    imagePaths = await seller.$$eval("[data-image-path]", (e) => e.map((x) => x.getAttribute("data-image-path")));
    assert(imagePaths.every((p) => p.startsWith(`${companyId}/`)), `yol şirket klasöründe değil: ${imagePaths}`);
    const sizes = [];
    for (const p of imagePaths) {
      for (const v of [p, p.replace(/\.jpg$/, "-thumb.jpg")]) {
        const r = await fetch(`${SB_URL}/storage/v1/object/public/catalog/${v}`);
        const b = Buffer.from(await r.arrayBuffer());
        assert(r.ok, `${v} ${r.status}`);
        const kb = b.length / 1024;
        const thumb = v.endsWith("-thumb.jpg");
        assert(kb <= (thumb ? 25 : 180), `${v} ${kb.toFixed(1)} KB hedefi aşıyor`);
        sizes.push(`${thumb ? "küçük" : "tam"} ${kb.toFixed(0)} KB`);
      }
    }
    // kaynak dosyalar 534 KB ve 274 KB
    return sizes.join(", ");
  });

  await step("5. sürükle-bırak yerine düğmeyle sıralama: ikinci görsel öne", async () => {
    const [btn] = await seller.$$("xpath/.//li[@data-image-path][2]//button[@aria-label='Öne al']");
    await btn.evaluate((x) => x.click());
    const order = await seller.$$eval("[data-image-path]", (e) => e.map((x) => x.getAttribute("data-image-path")));
    assert(order[0] === imagePaths[1] && order[1] === imagePaths[0], "sıra değişmedi");
    imagePaths = order;
    return "kapak = 2. dosya";
  });

  await step("6. taslak kaydet → düzenleme sayfası + indirilmiş maliyet (estimate_landed_cost)", async () => {
    await seller.click('button[name=intent][value=draft]');
    await waitUrl(seller, /\/tr\/proveedor\/productos\/[0-9a-f-]{36}\?guardado=draft/);
    productId = seller.url().match(/productos\/([0-9a-f-]{36})/)[1];
    await seller.waitForSelector("[data-testid=landed-preview]", { timeout: 15000 });
    const { data: lc, error } = await sbSeller.rpc("estimate_landed_cost", { p_product: productId, p_qty: 1000, p_dest_port: "VELAG" });
    if (error) throw error;
    const txt = await seller.$eval("[data-testid=landed-preview]", (e) => e.innerText);
    const tr = (n) => `$${new Intl.NumberFormat("tr-TR", { minimumFractionDigits: 2, maximumFractionDigits: n < 1 ? 3 : 2, useGrouping: "always" }).format(n)}`;
    assert(txt.includes(tr(Number(lc.per_unit_usd))), `birim ${tr(Number(lc.per_unit_usd))} önizlemede yok`);
    assert(txt.includes(tr(Number(lc.total_usd))), `toplam ${tr(Number(lc.total_usd))} önizlemede yok`);
    const { data: row } = await sbSeller.from("products").select("slug,status,hs_code,units_per_carton,carton_cbm,carton_kg,title").eq("id", productId).single();
    productSlug = row.slug;
    assert(row.status === "draft" && row.hs_code === "392310", `satır: ${JSON.stringify(row)}`);
    assert(!row.title.en, "en başlık boş kalmalı (sahte çeviri yok)");
    const { data: tiers } = await sbSeller.from("price_tiers").select("min_qty,unit_price_usd").eq("product_id", productId).order("min_qty");
    const { data: imgs } = await sbSeller.from("product_images").select("path,sort").eq("product_id", productId).order("sort");
    assert(tiers.length === 3 && imgs.length === 2 && imgs[0].path === imagePaths[0], `kademe ${tiers.length}, görsel ${imgs.length}`);
    return `≈ ${tr(Number(lc.per_unit_usd))}/adet puesto La Guaira (navlun ${lc.freight_usd}, vergi %${lc.duty_pct} ${lc.duty_basis} ${lc.duty_hs_prefix}), slug ${productSlug}`;
  });

  await step("7. taslak pazarda görünmez (oturumsuz)", async () => {
    await goto(anon, `/es/producto/${productSlug}`);
    await waitText(anon, "Producto no encontrado");
    return "ürün sayfası: bulunamadı";
  });

  await step("8. yayınla", async () => {
    await seller.click('button[name=intent][value=publish]');
    await waitUrl(seller, /guardado=active/);
    await waitText(seller, "Kaydedildi ve yayında");
    return "durum active";
  });

  await step("9. oturumsuz: pazarda arama → ürün sayfası (2 görsel, 3 kademe, maliyet)", async () => {
    await goto(anon, `/es?q=${encodeURIComponent(stamp)}`);
    const link = await anon.$(`a[href="/es/producto/${productSlug}"]`);
    assert(link, `"${stamp}" aramasında ürün yok`);
    const supplierLink = await anon.$(`a[href="/es/proveedores/${companySlug}"]`);
    assert(supplierLink, "kartta tedarikçi vitrini bağlantısı yok");
    await goto(anon, `/es/producto/${productSlug}`);
    const srcs = await anon.$$eval('section[aria-label="Fotos del producto"] img', (e) => e.map((x) => x.getAttribute("src")));
    assert(srcs[0].includes(imagePaths[0].split("/")[1]) && !srcs[0].includes("-thumb"), "ana görsel kapak değil");
    assert(srcs.filter((s) => s.includes("-thumb")).length === 2, `küçük resim sayısı: ${srcs.length}`);
    const tierRows = await anon.$$eval("section[aria-labelledby=p-title] table tbody tr", (r) => r.map((x) => x.innerText.replace(/\s+/g, " ")));
    assert(tierRows.length === 3, `kademe satırı ${tierRows.length}`);
    assert(/\$2,40/.test(tierRows[0]) && /\$2,10/.test(tierRows[1]) && /\$1,85/.test(tierRows[2]), `kademeler: ${tierRows}`);
    const { data: lc } = await sbSeller.rpc("estimate_landed_cost", { p_product: productId, p_qty: 1000, p_dest_port: "VELAG" });
    const calc = await anon.$eval("section[aria-labelledby=p-calc]", (e) => e.innerText);
    assert(calc.includes(usd(Number(lc.total_usd))), `hesaplayıcıda ${usd(Number(lc.total_usd))} yok`);
    const vit = await anon.$(`main a[href="/es/proveedores/${companySlug}"]`);
    assert(vit, "ürün sayfasında vitrin bağlantısı yok");
    return `kademeler ${tierRows.join(" | ")} · toplam ${usd(Number(lc.total_usd))}`;
  });

  await step("10. düzenle: ilk kademe fiyatı 2,40 → 2,30", async () => {
    await goto(seller, `/tr/proveedor/productos/${productId}`);
    await setInput(seller, (await seller.$$("input[name=tier_price]"))[0], "2,30");
    await seller.waitForFunction(() => /Kayıtlı verilerle/.test(document.body.innerText), { timeout: 5000 });
    await seller.click('button[name=intent][value=save]');
    await waitUrl(seller, /guardado=active/);
    await goto(anon, `/es/producto/${productSlug}`);
    const first = await anon.$eval("section[aria-labelledby=p-title] table tbody tr", (r) => r.innerText);
    assert(/\$2,30/.test(first), `pazarda yeni fiyat yok: ${first}`);
    return "pazarda $2,30";
  });

  await step("10b. save_product atomik: geçersiz kademe/görselle çağrı → hata, ürün + kademe + görsel değişmedi", async () => {
    const snap = async () => {
      const { data: p } = await sbSeller.from("products").select("title,moq,updated_at").eq("id", productId).single();
      const { data: t } = await sbSeller.from("price_tiers").select("min_qty,unit_price_usd").eq("product_id", productId).order("min_qty");
      const { data: i } = await sbSeller.from("product_images").select("path,sort").eq("product_id", productId).order("sort");
      return JSON.stringify({ p, t, i });
    };
    const before = await snap();
    const { data: p } = await sbSeller.from("products").select("category_id,moq,fob_port,lead_time_days").eq("id", productId).single();
    const body = { ...p, moq: Number(p.moq), title: { tr: `YARIM ${stamp}` }, unit: "pcs", status: "active" };
    const bad1 = await sbSeller.rpc("save_product", {
      p_id: productId,
      p_product: body,
      p_tiers: [{ min_qty: Number(p.moq), unit_price_usd: 2 }, { min_qty: Number(p.moq) * 2, unit_price_usd: 3 }],
      p_images: [],
    });
    const bad2 = await sbSeller.rpc("save_product", {
      p_id: productId,
      p_product: body,
      p_tiers: [{ min_qty: Number(p.moq), unit_price_usd: 2 }],
      p_images: [`${p.category_id}/yok.jpg`],
    });
    assert(bad1.error?.message === "invalid_input" && bad1.error?.details === "price_tiers", `kademe hatası: ${JSON.stringify(bad1.error)}`);
    assert(bad2.error?.message === "invalid_input" && bad2.error?.details === "images", `görsel hatası: ${JSON.stringify(bad2.error)}`);
    assert((await snap()) === before, "başarısız kayıt veriyi değiştirdi");
    return `${bad1.error.details} / ${bad2.error.details} reddi; ürün, kademeler ve görseller aynı`;
  });

  await step("11. Ürünlerim'den duraklat → pazarda yok", async () => {
    await goto(seller, "/tr/proveedor/productos");
    await seller.click(`[data-testid=my-products-table] tr[data-product-id="${productId}"] button[data-status-action=paused]`);
    await waitUrl(seller, /estado=paused/);
    await waitText(seller, "Ürün duraklatıldı");
    const chip = await seller.$eval(`[data-testid=my-products-table] tr[data-product-id="${productId}"]`, (e) => e.innerText);
    assert(/Duraklatıldı/.test(chip), "satırda durum değişmedi");
    await goto(anon, `/es?q=${encodeURIComponent(stamp)}`);
    assert(!(await anon.$(`a[href="/es/producto/${productSlug}"]`)), "duraklatılan ürün aramada çıktı");
    await goto(anon, `/es/producto/${productSlug}`);
    await waitText(anon, "Producto no encontrado");
    return "arama 0, ürün sayfası bulunamadı";
  });

  await step("12. şirket profili: sertifika + hakkında (es) + logo", async () => {
    await goto(seller, "/tr/proveedor/empresa");
    const note = await seller.$eval("[data-testid=private-note]", (e) => e.textContent);
    assert(/Herkese açık değildir/.test(note), "özel alan notu yok");
    const certs = await seller.$eval("#co-certs", (e) => e.value);
    await setInput(seller, "#co-certs", `${certs}, E2E-${stamp}`);
    await seller.$eval('[role=tab][id$="-tab-es"]', (e) => e.click());
    await setInput(seller, "#about-es", `Fábrica de pasta en Gaziantep. Prueba E2E ${stamp}.`);
    const logo = await seller.$("[data-testid=logo-input]");
    await logo.uploadFile(IMAGES[1]);
    await seller.waitForSelector("[data-testid=logo-preview]", { timeout: 30000 });
    await seller.click("main form button[type=submit]");
    await waitUrl(seller, /guardado=1/);
    await waitText(seller, "Profil kaydedildi");
    const { data: c } = await sbSeller.from("companies").select("logo_path,certifications").eq("id", companyId).single();
    logoPath = c.logo_path;
    assert(logoPath?.startsWith(`${companyId}/logo-`) && c.certifications.includes(`E2E-${stamp}`), JSON.stringify(c));
    const r = await fetch(`${SB_URL}/storage/v1/object/public/company/${logoPath}`);
    const kb = (await r.arrayBuffer()).byteLength / 1024;
    return `logo ${logoPath.split("/")[1]} (${kb.toFixed(0)} KB), sertifikalar ${c.certifications.join(", ")}`;
  });

  await step("13. vitrin (oturumsuz): sertifika, hakkında, logo, Contactar", async () => {
    await goto(anon, `/es/proveedores/${companySlug}`);
    const certs = await anon.$eval("[data-testid=certifications]", (e) => e.innerText);
    assert(certs.includes(`E2E-${stamp}`), "sertifika vitrinde yok");
    await waitText(anon, `Prueba E2E ${stamp}`);
    const logoImg = await anon.$(`img[src*="${logoPath.split("/")[1]}"]`);
    assert(logoImg, "logo vitrinde yok");
    assert(await anon.$("main form input[name=supplier]"), "Contactar formu yok");
    await goto(anon, "/es/proveedores?categoria=alimentos-y-bebidas");
    assert(await anon.$(`a[href="/es/proveedores/${companySlug}"]`), "dizinde kategori süzgecinde yok");
    await goto(anon, "/es/proveedores?categoria=mobiliario");
    assert(!(await anon.$(`a[href="/es/proveedores/${companySlug}"]`)), "yanlış kategoride listelendi");
    return "vitrin + dizin süzgeci";
  });

  await step("14. alıcı /proveedor/productos'a erişemez", async () => {
    await login(buyer, "comprador@trato.test");
    await goto(buyer, "/es/proveedor/productos");
    await waitText(buyer, "Esta sección es para cuentas de proveedor");
    assert(!(await buyer.$("[data-testid=my-products-table]")), "alıcı tabloyu gördü");
    await goto(buyer, `/es/proveedor/productos/${productId}`);
    await waitText(buyer, "Esta sección es para cuentas de proveedor");
    return "kısıt mesajı";
  });

  await step("15. başka tedarikçinin ürün düzenleme adresi açılmaz", async () => {
    const { data: other } = await sbSeller.from("products").select("id,slug,company_id").neq("company_id", companyId).eq("status", "active").limit(1).single();
    await goto(seller, `/tr/proveedor/productos/${other.id}`);
    await waitText(seller, "Ürün bulunamadı");
    assert(!(await seller.$("form input[name=title_tr]")), "form açıldı");
    // doğrudan yazma da RLS'e takılır
    const { data: upd } = await sbSeller.from("products").update({ status: "paused" }).eq("id", other.id).select("id");
    assert((upd ?? []).length === 0, "RLS başka şirketin ürününü güncelledi");
    return `${other.slug}: bulunamadı, doğrudan güncelleme 0 satır`;
  });

  await step("16. oturumsuz /proveedor/productos → giriş", async () => {
    await goto(anon, "/es/proveedor/productos");
    assert(anon.url().includes("/es/ingresar?next=%2Fes%2Fproveedor%2Fproductos"), anon.url());
    return anon.url().replace(BASE, "");
  });

  await step("17. test ürününü sil (+ depodaki görseller)", async () => {
    await goto(seller, `/tr/proveedor/productos/${productId}`);
    await seller.click("[data-confirm-delete]");
    await waitUrl(seller, /eliminado=1/);
    await waitText(seller, "Ürün silindi");
    const { data: row } = await sbSeller.from("products").select("id").eq("id", productId).maybeSingle();
    assert(!row, "satır silinmedi");
    for (const p of imagePaths) {
      const r = await fetch(`${SB_URL}/storage/v1/object/public/catalog/${p}`);
      assert(!r.ok, `${p} depoda kaldı (${r.status})`);
    }
    productId = null;
    return "satır + 4 dosya silindi";
  });

  if (errors.length) results.push(`WARN sayfa hataları: ${errors.join(" | ")}`);
} catch {
  // ayrıntı results içinde
} finally {
  // temizlik: ürün (adım 17 geçmediyse) ve şirket profili eski hâline
  if (productId) {
    await sbSeller.from("products").delete().eq("id", productId);
    if (imagePaths.length) await sbSeller.storage.from("catalog").remove(imagePaths.flatMap((p) => [p, p.replace(/\.jpg$/, "-thumb.jpg")]));
    results.push(`INFO test ürünü temizlikte silindi (${productId})`);
  }
  await sbSeller.from("companies").update({ about: companyBefore.about, certifications: companyBefore.certifications, logo_path: companyBefore.logo_path }).eq("id", companyId);
  if (logoPath && logoPath !== companyBefore.logo_path) await sbSeller.storage.from("company").remove([logoPath]);
  results.push("INFO şirket profili eski hâline döndürüldü");
  await browser.close();
}
console.log(results.join("\n"));
process.exitCode = results.some((r) => r.startsWith("FAIL")) ? 1 : 0;
