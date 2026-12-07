/**
 * supabase/errors.ts birim testi: toDataError / unwrap eşlemesi.
 * Not: Node tür-soyma kipi sınıf parametre özelliklerini çalıştıramadığından data/types.ts yerine
 * src/lib/test-data-types-stub.mjs (aynı şekilli DataError) yüklenir.
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { toDataError, unwrap } from "./errors.ts";
import { DataError } from "../types.ts";

test("RPC makine kodu message'tan alınır", () => {
  const e = toDataError({ message: "rate_limited" });
  assert.equal(e.code, "rate_limited");
  assert.equal(e.details, null);
});

test("makine kodunun details'i taşınır", () => {
  assert.equal(toDataError({ message: "invalid_input", details: "qty" }).details, "qty");
});

test("message'taki baş/son boşluk atılır", () => {
  assert.equal(toDataError({ message: "  not_found \n" }).code, "not_found");
});

test("null ve undefined → unavailable", () => {
  assert.equal(toDataError(null).code, "unavailable");
  assert.equal(toDataError(undefined).code, "unavailable");
});

test("Auth hatası error.code'unu kullanır", () => {
  assert.equal(toDataError({ name: "AuthApiError", code: "invalid_credentials", message: "Invalid login credentials" }).code, "invalid_credentials");
});

test("Auth hatasında kod biçimi bozuksa (büyük harf) unavailable", () => {
  const e = toDataError({ name: "AuthApiError", code: "BAD CODE", message: "Some sentence." });
  assert.equal(e.code, "unavailable");
});

test("Postgres 22xxx (geçersiz uuid) → invalid_input", () => {
  assert.equal(toDataError({ code: "22P02", message: 'invalid input syntax for type uuid: "x"' }).code, "invalid_input");
});

test("PGRST116 → not_found", () => {
  assert.equal(toDataError({ code: "PGRST116", message: "JSON object requested, multiple (or no) rows returned" }).code, "not_found");
});

test("serbest metin mesaj → unavailable, ham mesaj details'te", () => {
  const e = toDataError({ message: "connection refused to db.internal:5432" });
  assert.equal(e.code, "unavailable");
  assert.equal(e.details, "connection refused to db.internal:5432");
});

test("boş mesaj → unavailable, details null", () => {
  const e = toDataError({ message: "" });
  assert.equal(e.code, "unavailable");
  assert.equal(e.details, null);
});

test("kod biçimi: çok kısa, rakamla başlayan, büyük harfli ve çok uzun mesaj kod sayılmaz", () => {
  for (const m of ["ab", "1abc", "Not_Found", `a${"b".repeat(80)}`, "has space", "<script>"]) {
    assert.equal(toDataError({ message: m }).code, "unavailable", m);
  }
});

test("zaten DataError ise aynı örnek döner (hatalı biçimli olsa bile)", () => {
  const src = new DataError("order_closed");
  assert.equal(toDataError(src as never), src);
});

test("unwrap: veri varsa verir, hata yoksa fırlatmaz", () => {
  assert.deepEqual(unwrap({ data: { a: 1 }, error: null }), { a: 1 });
});

test("unwrap: hata varsa DataError fırlatır", () => {
  assert.throws(
    () => unwrap({ data: null, error: { message: "slot_taken" } }),
    (e: unknown) => e instanceof DataError && e.code === "slot_taken",
  );
});

test("unwrap: ne veri ne hata → null döner (çağıran denetlemeli)", () => {
  assert.equal(unwrap({ data: null, error: null }), null);
});

// 20261206000004: aynı kod, ayrıntıya göre farklı anlam → arayüzde ayrı metin için özel koda çevrilir
test("refineError: report_payment invalid_input/amount_usd → amount_exceeds_balance", async () => {
  const { refineError } = await import("./errors.ts");
  assert.equal(refineError("report_payment", new DataError("invalid_input", "amount_usd")).code, "amount_exceeds_balance");
  assert.equal(refineError("report_payment", new DataError("invalid_input", "method")).code, "invalid_input");
});

test("refineError: send_quote invalid_input/freight_usd → freight_not_allowed; DataError dışı aynen", async () => {
  const { refineError } = await import("./errors.ts");
  assert.equal(refineError("send_quote", new DataError("invalid_input", "freight_usd")).code, "freight_not_allowed");
  const other = new Error("x");
  assert.equal(refineError("send_quote", other), other);
});
