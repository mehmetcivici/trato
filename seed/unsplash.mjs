// Unsplash resmi API'siyle ürün fotoğrafı arar ve indirir. Anahtar: seed/.env içinde UNSPLASH_ACCESS_KEY=… (depoya girmez).
// DİKKAT: deneme kipi saatte 50 istek. search = 1 istek, get = 1 istek. Kalan hak her çağrıda yazılır.
//
//   node seed/unsplash.mjs search "stainless steel work table" --save <klasör> [--n 12] [--page 1] [--orientation landscape|portrait|squarish] [--color white]
//   node seed/unsplash.mjs get <fotoğraf id> <çıktı.jpg> --from <aynı klasör>
//
// search: her sonuç için  id | genişlik×yükseklik | baskın renk | fotoğrafçı | açıklama; 400 px önizlemeler <klasör>/<id>.jpg,
//         sonuç kayıtları <klasör>/results.json olarak iner (get bunu okur; ek istek harcamaz).
// get:    ~1600 px sürümü indirir, Unsplash kuralı gereği indirme sayacını tetikler, atıf satırını JSON olarak yazar.
import { readFileSync, writeFileSync, existsSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const envPath = join(here, ".env");
const env = existsSync(envPath)
  ? Object.fromEntries(
      readFileSync(envPath, "utf8")
        .split("\n")
        .filter((l) => l.includes("=") && !l.trim().startsWith("#"))
        .map((l) => [l.slice(0, l.indexOf("=")).trim(), l.slice(l.indexOf("=") + 1).trim()]),
    )
  : {};
const KEY = process.env.UNSPLASH_ACCESS_KEY || env.UNSPLASH_ACCESS_KEY;
if (!KEY) {
  console.error("UNSPLASH_ACCESS_KEY yok: seed/.env dosyasına UNSPLASH_ACCESS_KEY=… yazın.");
  process.exit(2);
}

const [cmd, ...rest] = process.argv.slice(2);
const flag = (name, dflt) => {
  const i = rest.indexOf(`--${name}`);
  return i >= 0 ? rest[i + 1] : dflt;
};
const positional = rest.filter((a, i) => !a.startsWith("--") && !(i > 0 && rest[i - 1].startsWith("--")));

async function api(url) {
  const res = await fetch(url, { headers: { Authorization: `Client-ID ${KEY}`, "Accept-Version": "v1" } });
  console.error(`kalan istek hakkı: ${res.headers.get("x-ratelimit-remaining")}/${res.headers.get("x-ratelimit-limit")}`);
  if (res.status === 403 || res.status === 429) {
    console.error(`hız sınırı ya da yetki (${res.status}): ${(await res.text()).slice(0, 160)}`);
    process.exit(3);
  }
  if (!res.ok) {
    console.error(`Unsplash ${res.status}: ${(await res.text()).slice(0, 200)}`);
    process.exit(1);
  }
  return res.json();
}

if (cmd === "search") {
  const q = positional[0];
  const save = flag("save");
  if (!q || !save) throw new Error("kullanım: search <sorgu> --save <klasör>");
  const params = new URLSearchParams({ query: q, per_page: flag("n", "12"), page: flag("page", "1"), content_filter: "high" });
  if (flag("orientation")) params.set("orientation", flag("orientation"));
  if (flag("color")) params.set("color", flag("color"));
  const d = await api(`https://api.unsplash.com/search/photos?${params}`);
  mkdirSync(save, { recursive: true });
  const prev = existsSync(join(save, "results.json")) ? JSON.parse(readFileSync(join(save, "results.json"), "utf8")) : {};
  console.log(`toplam ${d.total}`);
  for (const p of d.results) {
    prev[p.id] = {
      id: p.id,
      alt: p.alt_description ?? p.description ?? "",
      author: p.user?.name ?? "",
      page: p.links?.html,
      download_location: p.links?.download_location,
      raw: p.urls?.raw,
    };
    console.log([p.id, `${p.width}×${p.height}`, p.color, p.user?.name, (p.alt_description ?? "").slice(0, 80)].join(" | "));
    const r = await fetch(p.urls.small);
    if (r.ok) writeFileSync(join(save, `${p.id}.jpg`), Buffer.from(await r.arrayBuffer()));
  }
  writeFileSync(join(save, "results.json"), JSON.stringify(prev, null, 1));
} else if (cmd === "get") {
  const [id, out] = positional;
  const from = flag("from");
  if (!id || !out || !from) throw new Error("kullanım: get <id> <çıktı.jpg> --from <arama klasörü>");
  const rec = JSON.parse(readFileSync(join(from, "results.json"), "utf8"))[id];
  if (!rec) throw new Error(`kayıt yok: ${id} (önce aynı klasöre search --save)`);
  await api(rec.download_location); // Unsplash API kuralı: indirme sayacını tetikle
  const res = await fetch(`${rec.raw}&w=1600&q=85&fm=jpg&fit=max`);
  if (!res.ok) throw new Error(`indirme ${res.status}`);
  writeFileSync(out, Buffer.from(await res.arrayBuffer()));
  console.log(
    JSON.stringify({
      title: (rec.alt || `Unsplash photo ${id}`).slice(0, 120),
      author: rec.author,
      license: "Unsplash License",
      license_url: "https://unsplash.com/license",
      source_url: rec.page,
    }),
  );
} else {
  console.error("komut: search | get");
  process.exit(2);
}
