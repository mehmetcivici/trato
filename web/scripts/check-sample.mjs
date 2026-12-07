// "Solicitar muestra" akışı: numunesi olan üründe düğme görünür; alıcı tıklayınca sohbet, ürün iliştirilmiş ve
// taslak yazılı açılır (mesaj gönderilmez); tedarikçi düğmeyi görmez; oturumsuz kullanıcı girişe yönlenir.
// node scripts/check-sample.mjs   (BASE=http://localhost:3100 varsayılan; yerel Supabase + tohum gerekir)
import { readFileSync } from "node:fs";
import puppeteer from "puppeteer-core";
import { createClient } from "@supabase/supabase-js";

const BASE = process.env.BASE ?? "http://localhost:3100";
const SHOT = process.env.SHOT; // ör. ../docs/shots/web-product-sample.png
const env = Object.fromEntries(
  readFileSync(new URL("../.env.local", import.meta.url), "utf8")
    .split("\n")
    .filter((l) => l.includes("=") && !l.startsWith("#"))
    .map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]),
);
const svc = createClient(env.NEXT_PUBLIC_SUPABASE_URL, env.SUPABASE_SECRET_KEY ?? env.SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });
const pick = async (sample) => {
  const { data, error } = await svc.from("products").select("id,slug").eq("status", "active").eq("sample_available", sample).order("slug").limit(1);
  if (error || !data?.length) throw new Error(`ürün bulunamadı (sample=${sample}): ${error?.message ?? "yok"}`);
  return data[0];
};
const withSample = await pick(true);
const noSample = await pick(false).catch(() => null);

let fail = 0;
const ok = (cond, msg) => {
  console.log(`${cond ? "PASS" : "FAIL"} ${msg}`);
  if (!cond) fail++;
};
const browser = await puppeteer.launch({ executablePath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", headless: true });
const login = async (page, email) => {
  await page.goto(`${BASE}/es/ingresar`, { waitUntil: "networkidle0" });
  await page.type("#email", email);
  await page.type("#password", "Trato2026!");
  await Promise.all([page.waitForNavigation({ waitUntil: "networkidle0" }), page.click("main form button[type=submit]")]);
};
const open = async () => {
  const ctx = await browser.createBrowserContext();
  const page = await ctx.newPage();
  await page.setCacheEnabled(false);
  await page.setViewport({ width: 1440, height: 900 });
  return page;
};
const BTN = "[data-sample-request]";

// 1) oturumsuz: düğme var, tıklayınca girişe
const anon = await open();
await anon.goto(`${BASE}/es/producto/${withSample.slug}`, { waitUntil: "networkidle0" });
ok((await anon.$eval(BTN, (b) => b.innerText.trim()).catch(() => "")) === "Solicitar muestra", `oturumsuz: düğme görünür (${withSample.slug})`);
if (SHOT) await anon.screenshot({ path: SHOT });
await Promise.all([anon.waitForNavigation({ waitUntil: "networkidle0" }), anon.click(BTN)]);
ok(anon.url().includes("/es/ingresar?next="), `oturumsuz: girişe yönlenir (${anon.url().replace(BASE, "")})`);
if (noSample) {
  await anon.goto(`${BASE}/es/producto/${noSample.slug}`, { waitUntil: "networkidle0" });
  ok((await anon.$(BTN)) === null, `numunesi olmayan üründe düğme yok (${noSample.slug})`);
}

// 2) alıcı: sohbet + taslak + iliştirilmiş ürün, mesaj gönderilmez
const buyer = await open();
await login(buyer, "comprador@trato.test");
const before = (await svc.from("messages").select("id", { count: "exact", head: true })).count;
await buyer.goto(`${BASE}/es/producto/${withSample.slug}`, { waitUntil: "networkidle0" });
await Promise.all([buyer.waitForNavigation({ waitUntil: "networkidle0" }), buyer.click(BTN)]);
ok(/\/es\/mensajes\/[0-9a-f-]{36}\?producto=.*&muestra=1/.test(buyer.url()), `alıcı: sohbete gider (${buyer.url().replace(BASE, "").slice(0, 60)}…)`);
// sunucu eylemi yumuşak gezinmeyle yönlendirir; sohbet akışla gelir → yazı alanını bekle
await buyer.waitForSelector("textarea", { timeout: 20000 });
const draft = await buyer.$eval("textarea", (t) => t.value).catch(() => "");
ok(draft.startsWith("Quisiera solicitar una muestra de "), `alıcı: taslak yazılı — "${draft.slice(0, 70)}…"`);
const after = (await svc.from("messages").select("id", { count: "exact", head: true })).count;
ok(before === after, `alıcı: mesaj kendiliğinden gönderilmedi (${before} → ${after})`);
if (SHOT) await buyer.screenshot({ path: SHOT.replace(/\.png$/, "-chat.png") });

// 3) tedarikçi: düğme yok
const seller = await open();
await login(seller, "proveedor@trato.test");
await seller.goto(`${BASE}/es/producto/${withSample.slug}`, { waitUntil: "networkidle0" });
ok((await seller.$(BTN)) === null, "tedarikçi: düğme yok");

await browser.close();
console.log(fail ? `${fail} başarısız` : "hepsi geçti");
process.exit(fail ? 1 : 0);
