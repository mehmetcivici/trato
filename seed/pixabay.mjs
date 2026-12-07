// Pixabay resmi API'siyle ürün fotoğrafı arar ve indirir. Anahtar: seed/.env içinde PIXABAY_API_KEY=… (depoya girmez).
//
//   node seed/pixabay.mjs search "olive oil bottle" [--n 20] [--page 1] [--colors white] [--orientation horizontal|vertical] [--category food] [--save <klasör>]
//   node seed/pixabay.mjs get <fotoğraf id> <çıktı.jpg>
//
// search: her sonuç için  id | genişlik×yükseklik | yükleyen | etiketler; --save ile 640 px önizlemeler klasöre iner
// get:    1280 px sürümü indirir ve atıf satırını JSON olarak yazar (credits.json'a eklenecek alanlar).
// Sınır: 100 istek / 60 sn. Aynı sorguyu yinelemeyin; sonuçlar bu oturumda yeterlidir.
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
const KEY = process.env.PIXABAY_API_KEY || env.PIXABAY_API_KEY;
if (!KEY) {
  console.error("PIXABAY_API_KEY yok: seed/.env dosyasına PIXABAY_API_KEY=… yazın.");
  process.exit(2);
}

const [cmd, ...rest] = process.argv.slice(2);
const flag = (name, dflt) => {
  const i = rest.indexOf(`--${name}`);
  return i >= 0 ? rest[i + 1] : dflt;
};
const positional = rest.filter((a, i) => !a.startsWith("--") && !(i > 0 && rest[i - 1].startsWith("--")));

async function api(params) {
  const qs = new URLSearchParams({ key: KEY, image_type: "photo", safesearch: "true", ...params });
  const res = await fetch(`https://pixabay.com/api/?${qs}`);
  if (res.status === 429) {
    console.error(`hız sınırı (429). Sıfırlanma: ${res.headers.get("x-ratelimit-reset")} sn`);
    process.exit(3);
  }
  if (!res.ok) {
    console.error(`Pixabay ${res.status}: ${(await res.text()).slice(0, 200)}`);
    process.exit(1);
  }
  return res.json();
}

if (cmd === "search") {
  const q = positional[0];
  if (!q) throw new Error("sorgu gerekli");
  const params = { q, per_page: flag("n", "20"), page: flag("page", "1") };
  for (const k of ["colors", "orientation", "category"]) if (flag(k)) params[k] = flag(k);
  const d = await api(params);
  console.log(`toplam ${d.totalHits}`);
  const save = flag("save");
  if (save) mkdirSync(save, { recursive: true });
  for (const p of d.hits) {
    console.log([p.id, `${p.imageWidth}×${p.imageHeight}`, p.user, p.tags.slice(0, 90)].join(" | "));
    // --save <klasör>: 640 px önizlemeleri <id>.jpg olarak indirir (seed/sheet.py ile tek sayfada bakmak için)
    if (save) {
      const r = await fetch(p.webformatURL);
      if (r.ok) writeFileSync(join(save, `${p.id}.jpg`), Buffer.from(await r.arrayBuffer()));
    }
  }
} else if (cmd === "get") {
  const [id, out] = positional;
  if (!id || !out) throw new Error("kullanım: get <id> <çıktı.jpg>");
  const d = await api({ id });
  const p = d.hits?.[0];
  if (!p) throw new Error(`fotoğraf bulunamadı: ${id}`);
  const res = await fetch(p.largeImageURL);
  if (!res.ok) throw new Error(`indirme ${res.status}`);
  writeFileSync(out, Buffer.from(await res.arrayBuffer()));
  console.log(
    JSON.stringify({
      title: `Pixabay ${p.id}: ${p.tags}`.slice(0, 120),
      author: p.user,
      license: "Pixabay Content License",
      license_url: "https://pixabay.com/service/license-summary/",
      source_url: p.pageURL,
    }),
  );
} else {
  console.error("komut: search | get");
  process.exit(2);
}
