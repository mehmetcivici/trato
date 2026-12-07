/**
 * seo.ts birim testi: mutlak adres, hreflang, fit (kısaltma), pageMeta sınırları.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { absUrl, DESCRIPTION_MAX, fit, languageAlternates, localUrl, pageMeta, SITE_URL, TITLE_MAX } from "./seo.ts";

test("absUrl: kökten yol siteye bağlanır, başında / yoksa eklenir", () => {
  assert.equal(absUrl("/es/ayuda"), `${SITE_URL}/es/ayuda`);
  assert.equal(absUrl("es/ayuda"), `${SITE_URL}/es/ayuda`);
});

test("absUrl: zaten mutlak adres aynen döner", () => {
  assert.equal(absUrl("https://cdn.example.com/a.jpg"), "https://cdn.example.com/a.jpg");
});

test("absUrl: javascript: şeması mutlak sayılmaz, siteye bağlanır", () => {
  assert.ok(absUrl("javascript:alert(1)").startsWith(SITE_URL));
});

test("absUrl: // ile başlayan adres başka siteye gitmez", () => {
  assert.ok(absUrl("//evil.com/x").startsWith(SITE_URL));
});

test("localUrl: ana sayfa için sonda eğik çizgi yok, '/' ve '' aynı", () => {
  assert.equal(localUrl("es", "/"), `${SITE_URL}/es`);
  assert.equal(localUrl("tr", ""), `${SITE_URL}/tr`);
  assert.equal(localUrl("en", "/a"), `${SITE_URL}/en/a`);
});

test("languageAlternates: üç dil + x-default (= es)", () => {
  const a = languageAlternates("/x");
  assert.deepEqual(Object.keys(a).sort(), ["en", "es", "tr", "x-default"]);
  assert.equal(a["x-default"], a.es);
});

test("fit: boşlukları tek boşluğa indirger ve kırpar", () => {
  assert.equal(fit("  a  b\n c ", 100), "a b c");
});

test("fit: sınır içindeki metin değişmez", () => {
  assert.equal(fit("x".repeat(10), 10), "x".repeat(10));
});

test("fit: uzun metin sözcük sınırında kesilir ve en çok max uzunlukta", () => {
  const out = fit("palabra otra cosa más larga", 14);
  assert.ok(out.endsWith("…"));
  assert.ok(out.length <= 14);
  assert.equal(out, "palabra otra…");
});

test("fit: sözcük sınırı yoksa sert kesim", () => {
  assert.equal(fit("x".repeat(200), 10), `${"x".repeat(9)}…`);
});

test("fit: emoji vekil çiftini ortadan bölmez (yetim vekil yok)", () => {
  const out = fit("😀".repeat(70), 10);
  assert.ok(!/[\uD800-\uDBFF](?![\uDC00-\uDFFF])/.test(out), "yetim üst vekil");
  assert.ok(!/(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/.test(out), "yetim alt vekil");
});

test("fit: boş dize boş kalır", () => {
  assert.equal(fit("", 5), "");
});

test("fit: çok uzun girdi (100 bin karakter) hızlı ve sınırlı", () => {
  assert.ok(fit("ab ".repeat(40_000), DESCRIPTION_MAX).length <= DESCRIPTION_MAX);
});

test("pageMeta: başlık ve açıklama sınırlara uyar, kanonik ve dil alternatifleri var", () => {
  const m = pageMeta({ lang: "es", path: "/x", title: "T".repeat(300), description: "D ".repeat(300) });
  const title = m.title as string;
  assert.ok(title.length <= TITLE_MAX);
  assert.ok((m.description ?? "").length <= DESCRIPTION_MAX);
  assert.equal(m.alternates?.canonical, `${SITE_URL}/es/x`);
});

test("pageMeta: absolute başlıkta şablon uygulanmaz", () => {
  const m = pageMeta({ lang: "en", path: "", title: "Trato · Home", description: "d", absolute: true });
  assert.deepEqual(m.title, { absolute: "Trato · Home" });
});

test("pageMeta: görsel yoksa summary, varsa summary_large_image ve mutlak adres", () => {
  const a = pageMeta({ lang: "es", path: "", title: "t", description: "d" });
  const b = pageMeta({ lang: "es", path: "", title: "t", description: "d", image: "/img/a.jpg" });
  assert.equal((a.twitter as { card: string }).card, "summary");
  assert.equal((b.twitter as { card: string }).card, "summary_large_image");
  assert.deepEqual((b.openGraph as { images: unknown }).images, [{ url: `${SITE_URL}/img/a.jpg` }]);
});

test("pageMeta: og:locale dile göre, alternateLocale diğer ikisi", () => {
  const m = pageMeta({ lang: "tr", path: "", title: "t", description: "d" });
  const og = m.openGraph as { locale: string; alternateLocale: string[] };
  assert.equal(og.locale, "tr_TR");
  assert.deepEqual(og.alternateLocale.sort(), ["en_US", "es_VE"]);
});
