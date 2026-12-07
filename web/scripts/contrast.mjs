#!/usr/bin/env node
/**
 * Basit WCAG AA kontrast denetimi: görünür metin ögelerinin renk / zemin oranı.
 *   node scripts/contrast.mjs /es /es/producto/toalla-algodon-70x140 …
 * Saydam zeminde en yakın opak ata zemini alınır; görsel üstündeki metin ve gizli ögeler atlanır.
 */
import puppeteer from "puppeteer-core";

const urls = process.argv.slice(2);
const BASE = process.env.BASE ?? "http://localhost:3100";
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const browser = await puppeteer.launch({ executablePath: CHROME, headless: true });
let failures = 0;
for (const url of urls.length ? urls : ["/es"]) {
  for (const width of [390, 1440]) {
    const page = await browser.newPage();
    await page.setViewport({ width, height: 900 });
    await page.goto(BASE + url, { waitUntil: "networkidle0" });
    const bad = await page.evaluate(() => {
      const parse = (c) => {
        const m = c.match(/rgba?\(([^)]+)\)/);
        if (!m) {
          // color(srgb r g b / a) — color-mix çıktısı
          const n = c.match(/color\(srgb ([\d.]+) ([\d.]+) ([\d.]+)(?: \/ ([\d.]+))?\)/);
          return n ? [n[1] * 255, n[2] * 255, n[3] * 255, n[4] === undefined ? 1 : Number(n[4])] : null;
        }
        const p = m[1].split(/[ ,/]+/).filter(Boolean).map(Number);
        return [p[0], p[1], p[2], p[3] ?? 1];
      };
      const lum = ([r, g, b]) => {
        const f = (v) => ((v /= 255) <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
        return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
      };
      const bgOf = (el) => {
        for (let e = el; e; e = e.parentElement) {
          const cs = getComputedStyle(e);
          if (cs.backgroundImage !== "none" && e.tagName !== "BODY") return null; // görsel/desen: atla
          const c = parse(cs.backgroundColor);
          if (c && c[3] > 0.9) return c;
        }
        return [255, 255, 255, 1];
      };
      const out = [];
      for (const el of document.querySelectorAll("body *")) {
        const own = [...el.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim());
        if (!own) continue;
        const cs = getComputedStyle(el);
        const r = el.getBoundingClientRect();
        if (r.width < 2 || r.height < 2 || cs.visibility === "hidden" || cs.opacity === "0") continue;
        if (el.closest(".sr-only,[aria-hidden=true],:disabled,[disabled]")) continue;
        const fg = parse(cs.color);
        const bg = bgOf(el);
        if (!fg || !bg) continue;
        const a = fg[3];
        const mixed = [0, 1, 2].map((i) => fg[i] * a + bg[i] * (1 - a));
        const L1 = lum(mixed), L2 = lum(bg);
        const ratio = (Math.max(L1, L2) + 0.05) / (Math.min(L1, L2) + 0.05);
        const size = parseFloat(cs.fontSize), bold = Number(cs.fontWeight) >= 700;
        const large = size >= 24 || (bold && size >= 18.66);
        if (ratio < (large ? 3 : 4.5)) out.push(`${ratio.toFixed(2)} ${size}px "${el.textContent.trim().slice(0, 40)}" ${cs.color} on rgb(${bg.slice(0, 3).map(Math.round)})`);
      }
      return [...new Set(out)].slice(0, 20);
    });
    failures += bad.length;
    console.log(`${url} @${width}: ${bad.length ? "\n  " + bad.join("\n  ") : "OK"}`);
    await page.close();
  }
}
await browser.close();
process.exitCode = failures ? 1 : 0;
