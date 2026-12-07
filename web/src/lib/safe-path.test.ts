import { test } from "node:test";
import assert from "node:assert/strict";
import { safeLocalPath } from "./safe-path.ts";

test("safeLocalPath: aynı site yollarına izin verir", () => {
  assert.equal(safeLocalPath("/es/productos/x?a=1#b", "/es"), "/es/productos/x?a=1#b");
  assert.equal(safeLocalPath("/", "/es"), "/");
});

test("safeLocalPath: dış adres, protokol-göreli ve ters eğik çizgi varyantları varsayılana düşer", () => {
  for (const bad of ["https://kotu.site", "http://kotu.site/x", "//kotu.site", "/\\kotu.site", "/\\/kotu.site", "/a\\b", "javascript:alert(1)", "kotu", "", "/a\nb", "/a\tb", null, undefined, 5]) {
    assert.equal(safeLocalPath(bad, "/es"), "/es", String(bad));
  }
});
