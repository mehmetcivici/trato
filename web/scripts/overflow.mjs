#!/usr/bin/env node
/** Yatay taşma avcısı: node scripts/overflow.mjs /es 390 → sayfa genişliğini aşan ögeleri listeler. */
import puppeteer from "puppeteer-core";

const [url = "/es", w = "390"] = process.argv.slice(2);
const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const browser = await puppeteer.launch({ executablePath: CHROME, headless: true });
const page = await browser.newPage();
await page.setViewport({ width: Number(w), height: 800 });
await page.goto(BASE + url, { waitUntil: "networkidle0" });
const out = await page.evaluate((ALL) => {
  const W = document.documentElement.clientWidth;
  const res = [];
  for (const el of document.querySelectorAll("body *")) {
    const r = el.getBoundingClientRect();
    if (r.right > W + 1 && r.width > 0) {
      // yalnız taşan en dıştaki ögeler: üstü taşmıyorsa ya da kaydırılabilir kapsayıcı değilse
      let p = el.parentElement, clipped = false;
      while (p && p !== document.body) {
        const cs = getComputedStyle(p);
        if (/(auto|scroll|hidden|clip)/.test(cs.overflowX)) { clipped = true; break; }
        p = p.parentElement;
      }
      if (!clipped || ALL) res.push(`${el.tagName.toLowerCase()}.${String(el.className).slice(0, 90)} right=${Math.round(r.right)} w=${Math.round(r.width)}`);
    }
  }
  return { W, sw: document.documentElement.scrollWidth, res: res.filter(x => !/^(li|a|span)\./.test(x)).slice(0, 25) };
}, Boolean(process.env.ALL));
console.log(JSON.stringify(out, null, 2));
await browser.close();
