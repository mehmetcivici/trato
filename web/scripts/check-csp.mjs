// CSP ihlali denetimi: ana sayfaları üç rolle gezer, tarayıcının bildirdiği her ihlali listeler.
// node scripts/check-csp.mjs   (BASE=http://localhost:3100 varsayılan)
import puppeteer from "puppeteer-core";

const BASE = process.env.BASE ?? "http://localhost:3100";
const PASS = "Trato2026!";
const ROUTES = {
  anon: ["/es", "/es/ayuda", "/es/ayuda/costo-puesto", "/es/solicitudes", "/es/proveedores", "/es/ingresar", "/es/registro", "/tr", "/en"],
  "comprador@trato.test": ["/es", "/es/mensajes", "/es/pedidos", "/es/notificaciones", "/es/cuenta", "/es/solicitudes"],
  "proveedor@trato.test": ["/es/panel", "/es/panel/productos", "/es/panel/empresa", "/es/mensajes", "/es/pedidos"],
  "admin@trato.test": ["/es/admin"],
};

const browser = await puppeteer.launch({ executablePath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", headless: true });
const violations = [];
let pages = 0;
for (const [who, routes] of Object.entries(ROUTES)) {
  const ctx = await browser.createBrowserContext();
  const p = await ctx.newPage();
  await p.setCacheEnabled(false);
  await p.evaluateOnNewDocument(() => {
    window.__csp = [];
    document.addEventListener("securitypolicyviolation", (e) => window.__csp.push(`${e.violatedDirective} ← ${e.blockedURI || "inline"} (${e.sourceFile ?? ""}:${e.lineNumber ?? ""})`));
  });
  const collect = async (path) => {
    pages++;
    const res = await p.goto(`${BASE}${path}`, { waitUntil: "networkidle0", timeout: 45000 });
    if (!res.headers()["content-security-policy"]) violations.push(`${who} ${path}: CSP başlığı yok`);
    await new Promise((r) => setTimeout(r, 400));
    for (const v of await p.evaluate(() => window.__csp ?? [])) violations.push(`${who} ${path}: ${v}`);
  };
  if (who !== "anon") {
    await p.goto(`${BASE}/es/ingresar`, { waitUntil: "networkidle0" });
    await p.type("#email", who);
    await p.type("#password", PASS);
    await Promise.all([p.waitForNavigation({ waitUntil: "networkidle0" }), p.click("main form button[type=submit]")]);
  }
  for (const r of routes) await collect(r).catch((e) => violations.push(`${who} ${r}: ${e.message}`));
  // Ürün ayrıntısı + sohbet: listeden ilk bağlantı
  const first = async (sel) => p.$$eval(sel, (as) => as.map((a) => a.getAttribute("href")).find(Boolean)).catch(() => null);
  if (who === "anon") { await p.goto(`${BASE}/es`, { waitUntil: "networkidle0" }); const h = await first("main a[href*='/producto']"); if (h) await collect(h); }
  if (who.startsWith("comprador")) { await p.goto(`${BASE}/es/mensajes`, { waitUntil: "networkidle0" }); const h = await first("a[href^='/es/mensajes/']"); if (h) await collect(h); await p.goto(`${BASE}/es/pedidos`, { waitUntil: "networkidle0" }); const o = await first("a[href^='/es/pedidos/']"); if (o) await collect(o); }
  await ctx.close();
}
await browser.close();
console.log(violations.length ? violations.join("\n") : "ihlal yok");
console.log(`${pages} sayfa, ${violations.length} ihlal`);
process.exit(violations.length ? 1 : 0);
