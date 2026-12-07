#!/usr/bin/env node
/**
 * Etkileşim duman testi — SABİT VERİYLE: TRATO_DATA=fixtures npm run dev, sonra node scripts/smoke.mjs
 * (Supabase ile uçtan uca test: scripts/e2e.mjs)
 * 1) hesaplayıcı: adet değişince döküm güncellenir  2) varış limanı seçici etiketi değiştirir
 * 3) sohbet: Enter gönderir, Shift+Enter satır ekler  4) teklif kabulü sistem mesajı üretir
 * 5) klavye: ilk Tab "Saltar al contenido" bağlantısına gider
 * Not: sabit veri süreç belleğindedir; test yazma yapar (sunucuyu yeniden başlatınca sıfırlanır).
 */
import puppeteer from "puppeteer-core";

const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const browser = await puppeteer.launch({ executablePath: CHROME, headless: true });
const results = [];
const check = (name, ok, extra = "") => results.push(`${ok ? "PASS" : "FAIL"} ${name}${extra ? " — " + extra : ""}`);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const text = (page) => page.evaluate(() => document.body.innerText);

try {
  const page = await browser.newPage();
  await page.setViewport({ width: 1440, height: 900 });
  const errors = [];
  page.on("pageerror", (e) => errors.push(String(e)));

  // 1) hesaplayıcı
  await page.goto(`${BASE}/es/producto/toalla-algodon-70x140`, { waitUntil: "networkidle0" });
  const before = await page.$eval("#p-calc", (el) => el.closest("section").innerText);
  const qty = await page.$("#p-calc ~ * input, section[aria-labelledby=p-calc] input");
  await qty.evaluate((el) => el.select());
  await qty.type("3000");
  await sleep(1500);
  const after = await page.$eval("section[aria-labelledby=p-calc]", (el) => el.innerText);
  check("calculadora actualiza con 3.000", before !== after && after.includes("3.000 und × $3,55"), after.match(/Total puesto en [^\n]*\n[^\n]*/)?.[0]?.replace("\n", " "));

  // 2) varış limanı
  await page.select("header select", "VEPBL");
  await sleep(1500);
  const t2 = await text(page);
  check("puerto destino → Puerto Cabello", t2.includes("puesto en Puerto Cabello"));
  await page.select("header select", "VELAG");
  await sleep(800);

  // 3) sohbet
  await page.goto(`${BASE}/es/mensajes/c0417000-0000-4000-8000-000000000004`, { waitUntil: "networkidle0" });
  await page.focus("#composer");
  await page.keyboard.type("Línea uno");
  await page.keyboard.down("Shift");
  await page.keyboard.press("Enter");
  await page.keyboard.up("Shift");
  await page.keyboard.type("línea dos");
  const val = await page.$eval("#composer", (el) => el.value);
  check("Shift+Enter añade línea", val === "Línea uno\nlínea dos");
  await page.keyboard.press("Enter");
  await sleep(1500);
  const t3 = await text(page);
  check("Enter envía mensaje", t3.includes("Línea uno") && (await page.$eval("#composer", (el) => el.value)) === "");

  // 4) teklif kabulü
  await page.goto(`${BASE}/es/mensajes/c0417000-0000-4000-8000-000000000001`, { waitUntil: "networkidle0" });
  const [accept] = await page.$$("xpath/.//button[contains(., 'Aceptar cotización')]");
  if (accept) {
    await accept.click();
    await sleep(2000);
    const t4 = await text(page);
    check("aceptar cotización → pedido creado", /Cotización aceptada · pedido TRT-26-\d+ creado/.test(t4) && t4.includes("Aceptada"));
  } else check("aceptar cotización", false, "botón no encontrado");

  // 5) klavye
  await page.goto(`${BASE}/es`, { waitUntil: "networkidle0" });
  await page.keyboard.press("Tab");
  const focused = await page.evaluate(() => ({ text: document.activeElement?.textContent, outline: getComputedStyle(document.activeElement).outlineStyle }));
  check("primer Tab → saltar al contenido", focused.text === "Saltar al contenido", JSON.stringify(focused));

  check("sin errores de página", errors.length === 0, errors.join(" | "));
} finally {
  await browser.close();
}
console.log(results.join("\n"));
process.exitCode = results.some((r) => r.startsWith("FAIL")) ? 1 : 0;
