/** safe-action.ts birim testi: ağ hatasında sunucu eylemi reddi satır içi sonuca döner; Next kontrol akışı geçer. */
import { test } from "node:test";
import assert from "node:assert/strict";
import { safeAction } from "./safe-action.ts";

test("safeAction: başarılı sonuç olduğu gibi döner", async () => {
  assert.deepEqual(await safeAction(async () => ({ ok: true as const, value: 1 })), { ok: true, value: 1 });
});

test("safeAction: eylem sonucu hata ise olduğu gibi döner", async () => {
  assert.deepEqual(await safeAction(async () => ({ ok: false as const, error: "rate_limited" })), { ok: false, error: "rate_limited" });
});

test("safeAction: ağ reddi (TypeError: Failed to fetch) → {ok:false, error:'unavailable', network:true}", async () => {
  const r = await safeAction(async () => {
    throw new TypeError("Failed to fetch");
  });
  assert.deepEqual(r, { ok: false, error: "unavailable", network: true });
});

test("safeAction: digest'li Next kontrol akışı hatası (redirect) yeniden fırlatılır", async () => {
  const e = Object.assign(new Error("NEXT_REDIRECT"), { digest: "NEXT_REDIRECT;replace;/es;307;" });
  await assert.rejects(() => safeAction(async () => { throw e; }), (x) => x === e);
});
