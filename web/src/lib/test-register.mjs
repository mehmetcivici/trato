// Test koşucusu için çözümleyici: `@/…` takma adı ve uzantısız göreli içe aktarmalar (.ts) — kaynağı değiştirmeden.
// Kullanım: node --import ./src/lib/test-register.mjs --test …
import { register } from "node:module";
register("./test-resolve.mjs", import.meta.url);
