// Canlı (ya da herhangi bir) kurulum için salt-okunur duman testi: giriş, pazar, ürün, mesajlar, siparişler.
// Veri yazmaz. Kullanım: BASE=https://… EMAIL=comprador@trato.test PASSWORD=… node scripts/check-live.mjs
import puppeteer from "puppeteer-core";

const { BASE, EMAIL, PASSWORD, SHOT } = process.env;
if (!BASE || !EMAIL || !PASSWORD) {
  console.error("BASE, EMAIL ve PASSWORD gerekli");
  process.exit(2);
}
let fail = 0;
const ok = (cond, msg) => {
  console.log(`${cond ? "PASS" : "FAIL"} ${msg}`);
  if (!cond) fail++;
};
const browser = await puppeteer.launch({ executablePath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", headless: true });
const page = await browser.newPage();
await page.setCacheEnabled(false);
await page.setViewport({ width: 1440, height: 900 });
const errors = [];
page.on("pageerror", (e) => errors.push(String(e).slice(0, 160)));
page.on("console", (m) => {
  if (m.type() === "error" && !/favicon|Failed to load resource/.test(m.text())) errors.push(m.text().slice(0, 160));
});
const go = (path) => page.goto(`${BASE}${path}`, { waitUntil: "networkidle0", timeout: 60000 });

await go("/es");
const cards = await page.$$eval("main a[href*='/producto/']", (as) => new Set(as.map((a) => a.getAttribute("href"))).size);
ok(cards >= 20, `pazar: ${cards} ürün bağlantısı`);
const broken = await page.$$eval("main img", (is) => is.filter((i) => i.complete && i.naturalWidth === 0).length);
ok(broken === 0, `pazar: kırık görsel ${broken}`);
if (SHOT) await page.screenshot({ path: SHOT });

await go("/es/ingresar");
await page.type("#email", EMAIL);
await page.type("#password", PASSWORD);
await Promise.all([page.waitForNavigation({ waitUntil: "networkidle0", timeout: 60000 }), page.click("main form button[type=submit]")]);
ok(!page.url().includes("/ingresar"), `giriş: ${page.url().replace(BASE, "")}`);

await go("/es/mensajes");
await page.waitForSelector("a[href^='/es/mensajes/']", { timeout: 30000 }).catch(() => {});
const convs = await page.$$eval("a[href^='/es/mensajes/']", (as) => as.length);
ok(convs >= 1, `mensajes: ${convs} sohbet`);
const first = await page.$eval("a[href^='/es/mensajes/']", (a) => a.getAttribute("href")).catch(() => null);
if (first) {
  await go(first);
  await page.waitForSelector("textarea", { timeout: 30000 }).catch(() => {});
  ok((await page.$("textarea")) !== null, "sohbet: yazı alanı var");
}

await go("/es/pedidos");
await page.waitForSelector("a[href^='/es/pedidos/']", { timeout: 30000 }).catch(() => {});
const orders = await page.$$eval("a[href^='/es/pedidos/']", (as) => as.length);
ok(orders >= 1, `pedidos: ${orders} sipariş bağlantısı`);

await go("/es/producto/aceite-de-oliva-5l");
ok((await page.$("[data-sample-request]")) !== null, "ürün: numune düğmesi var");
const landed = await page.evaluate(() => /puesto en/i.test(document.body.innerText));
ok(landed, "ürün: indirilmiş maliyet görünüyor");

ok(errors.length === 0, `sayfa hatası: ${errors.length}${errors.length ? " — " + errors.slice(0, 3).join(" | ") : ""}`);
await browser.close();
console.log(fail ? `${fail} başarısız` : "hepsi geçti");
process.exit(fail ? 1 : 0);
