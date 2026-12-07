/**
 * markdown.ts birim testi + content/ içindeki 21 dosyanın tutarlılığı (başlık/açıklama sınırı, kalıntı yer tutucu,
 * üç dilde aynı yapı, bağlantı hedefleri).
 * Çalıştır: node --test src/lib/markdown.test.ts
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { inline, parseMarkdown, plainText, slugify } from "./markdown.ts";
import { GUIDE_SLUGS } from "./guide-slugs.ts";

test("ön bilgi, {{brand}}, başlıklar, liste, tablo hizası, kaçış", () => {
  const d = parseMarkdown(
    [
      "---",
      'title: "A {{brand}}"',
      'description: "B"',
      'slug: "x"',
      "---",
      "",
      "# Başlık {{brand}}",
      "",
      "Giriş **kalın** ve [bağlantı](/pagos).",
      "",
      "## İkinci Bölüm",
      "1. bir",
      "2. iki",
      "",
      "| A | B | C |",
      "|---|:-:|---:|",
      "| x | y | 1,5 |",
      "",
      "\\* dipnot",
    ].join("\n"),
    { brand: "Trato" },
  );
  assert.equal(d.meta.title, "A Trato");
  assert.equal(d.h1, "Başlık Trato");
  assert.deepEqual(d.blocks.map((b) => b.t), ["p", "h2", "ol", "table", "p"]);
  const t = d.blocks[3];
  assert.ok(t.t === "table");
  assert.deepEqual(t.align, ["l", "c", "r"]);
  const last = d.blocks[4];
  assert.ok(last.t === "p" && plainText(last.c) === "* dipnot");
  assert.equal(slugify("İkinci Bölüm"), "ikinci-bolum");
  assert.deepEqual(inline("**a** [b](/c)").map((n) => n.t), ["strong", "text", "link"]);
});

const ROOT = join(process.cwd(), "..", "content");
for (const slug of GUIDE_SLUGS) {
  for (const lang of ["es", "tr", "en"]) {
    test(`content/${slug}/${lang}.md`, () => {
      const raw = readFileSync(join(ROOT, slug, `${lang}.md`), "utf8");
      const d = parseMarkdown(raw, { brand: "Trato" });
      assert.equal(d.meta.slug, slug);
      assert.ok(d.meta.title.length > 0 && d.meta.title.length <= 52, `başlık ${d.meta.title.length}`);
      assert.ok(d.meta.description.length > 0 && d.meta.description.length <= 155, `açıklama ${d.meta.description.length}`);
      assert.equal(d.h1, d.meta.title);
      assert.ok(!/\{\{|\}\}/.test(JSON.stringify(d)), "yer tutucu kalıntısı");
      for (const m of raw.matchAll(/\]\((\/[a-z-]+)\)/g)) assert.ok((GUIDE_SLUGS as readonly string[]).includes(m[1].slice(1)), `bağlantı ${m[1]}`);
      // ayrıştırıcının yutmadığı ham işaretler kalmamalı
      const text = d.blocks.map((b) => JSON.stringify(b)).join("");
      assert.ok(!text.includes("**"), "kapanmamış kalın");
    });
  }
  test(`content/${slug}: üç dilde aynı yapı (blok türleri, tablo boyutu)`, () => {
    const sig = (lang: string) =>
      parseMarkdown(readFileSync(join(ROOT, slug, `${lang}.md`), "utf8"), { brand: "Trato" }).blocks.map((b) =>
        b.t === "table" ? `table${b.head.length}x${b.rows.length}` : b.t === "ul" || b.t === "ol" ? `${b.t}${b.items.length}` : b.t,
      );
    assert.deepEqual(sig("tr"), sig("es"));
    assert.deepEqual(sig("en"), sig("es"));
  });
}
