#!/usr/bin/env node
/** Sayfa ağırlığı (aktarılan bayt, türe göre): node scripts/weight.mjs /es /es/producto/… */
import puppeteer from "puppeteer-core";
const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const browser = await puppeteer.launch({ executablePath: CHROME, headless: true });
for (const url of process.argv.slice(2)) {
  const page = await browser.newPage();
  await page.setViewport({ width: 390, height: 844 });
  const cdp = await page.createCDPSession();
  await cdp.send("Network.enable");
  const types = new Map(), sizes = {};
  cdp.on("Network.responseReceived", (e) => types.set(e.requestId, e.type));
  cdp.on("Network.loadingFinished", (e) => {
    const t = types.get(e.requestId) ?? "Other";
    sizes[t] = (sizes[t] ?? 0) + e.encodedDataLength;
  });
  await page.goto(BASE + url, { waitUntil: "networkidle0" });
  const kb = Object.fromEntries(Object.entries(sizes).map(([k, v]) => [k, `${(v / 1024).toFixed(1)} KB`]));
  console.log(url, JSON.stringify(kb));
  await page.close();
}
await browser.close();
