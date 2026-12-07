#!/usr/bin/env node
/** PWA simgeleri: public/brand/icon.svg → public/icons/*.png (gerçek Chrome ile). node scripts/icons.mjs */
import puppeteer from "puppeteer-core";
import { readFile, mkdir } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const svg = await readFile(path.join(root, "public/brand/icon.svg"), "utf8");
const CHROME = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
await mkdir(path.join(root, "public/icons"), { recursive: true });
const browser = await puppeteer.launch({ executablePath: CHROME, headless: true });
const page = await browser.newPage();
for (const [name, size] of [["icon-192.png", 192], ["icon-512.png", 512], ["apple-touch-icon.png", 180], ["favicon-32.png", 32]]) {
  await page.setViewport({ width: size, height: size, deviceScaleFactor: 1 });
  await page.setContent(`<html><body style="margin:0">${svg.replace(/width="512" height="512"/, `width="${size}" height="${size}"`)}</body></html>`);
  await page.screenshot({ path: path.join(root, "public/icons", name), clip: { x: 0, y: 0, width: size, height: size } });
  console.log("public/icons/" + name);
}
await browser.close();
