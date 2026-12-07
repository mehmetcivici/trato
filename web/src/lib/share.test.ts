/** share.ts birim testi: WhatsApp paylaşım bağlantısı (BRIEF §1.8) — kişisel veri içermeyen metin, doğru kodlama. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { waLink } from "./share.ts";

test("waLink: wa.me/?text= ve metin tamamen kodlanır (satır sonu, &, ?, #, Türkçe harf)", () => {
  const url = waLink("Pedido TRT-26-000001: İstanbul → La Guaira & más?\n#1");
  assert.ok(url.startsWith("https://wa.me/?text="));
  assert.equal(decodeURIComponent(url.slice("https://wa.me/?text=".length)), "Pedido TRT-26-000001: İstanbul → La Guaira & más?\n#1");
  assert.ok(!url.slice(20).includes("&") && !url.slice(20).includes("#") && !url.includes("\n"));
});

test("waLink: çok uzun metin 1500 karakterde kesilir (WhatsApp bağlantı sınırı)", () => {
  const url = waLink("x".repeat(5000));
  assert.equal(decodeURIComponent(url.split("text=")[1]).length, 1500);
});
