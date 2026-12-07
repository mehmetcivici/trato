// Ana sayfanın (pazar) tam sayfa görüntüsünü alır: node scripts/home-shot.mjs [çıktı.png] [genişlik] [yol]
import puppeteer from "puppeteer-core";

const out = process.argv[2] ?? "../docs/shots/web-home-1440.png";
const width = Number(process.argv[3] ?? 1440);
const path = process.argv[4] ?? "/es";
const BASE = process.env.BASE ?? "http://localhost:3100";
const b = await puppeteer.launch({ executablePath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", headless: true });
const p = await b.newPage();
await p.setCacheEnabled(false);
await p.setViewport({ width, height: 900 });
await p.goto(`${BASE}${path}`, { waitUntil: "networkidle0" });
// tembel yüklenen görseller için sayfayı baştan sona kaydır
await p.evaluate(async () => {
  for (let y = 0; y < document.body.scrollHeight; y += 600) {
    window.scrollTo(0, y);
    await new Promise((r) => setTimeout(r, 120));
  }
  window.scrollTo(0, 0);
});
await p.evaluate(() => Promise.all([...document.images].filter((i) => !i.complete).map((i) => new Promise((r) => ((i.onload = r), (i.onerror = r))))));
await p.screenshot({ path: out, fullPage: true });
console.log(out);
await b.close();
