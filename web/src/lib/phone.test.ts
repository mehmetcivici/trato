/** phone.ts birim testi: uluslararası telefon normalleştirme (hesap formu; "use server" dosyasından taşındı). */
import { test } from "node:test";
import assert from "node:assert/strict";
import { normalizePhone } from "./phone.ts";

test("normalizePhone: boşluk, tire, nokta, parantez atılır", () => {
  assert.equal(normalizePhone("+58 (412) 555-0123"), "+584125550123");
  assert.equal(normalizePhone("+90 532.555.01.23"), "+905325550123");
});

test("normalizePhone: 00 öneki + ile değişir", () => {
  assert.equal(normalizePhone("0058 412 555 0123"), "+584125550123");
});

test("normalizePhone: ülke kodu olmayan, 0 ile başlayan ülke kodu, çok kısa/uzun → null", () => {
  for (const v of ["0412 555 0123", "+0412555012", "+5812345", "+58123456789012345", "", "abc", "+58 412 555 0123 ext 4"]) {
    assert.equal(normalizePhone(v), null, v);
  }
});

test("normalizePhone: sınırlar 8 ve 15 hane", () => {
  assert.equal(normalizePhone("+12345678"), "+12345678");
  assert.equal(normalizePhone("+123456789012345"), "+123456789012345");
});
