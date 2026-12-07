#!/usr/bin/env node
// Trato tohum verisi doğrulayıcı. Bağımlılık yok: `node seed/validate.mjs`
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const errors = [];
const warns = [];
const err = (m) => errors.push(m);
const warn = (m) => warns.push(m);

const LANGS = ['es', 'tr', 'en'];
const PORTS_TR = ['TRMER', 'TRIST', 'TRIZM'];
const PORTS_VE = ['VELAG', 'VEPBL', 'VEMAR', 'VEGUT'];
const UNITS = ['pcs', 'kg', 'm2', 'm', 'set', 'box', 'ton'];
const EMP = ['1-10', '11-50', '51-200', '201-500', '500+'];
const VERIF = ['verified', 'pending', 'none'];
const SLUG = /^[a-z0-9]+(-[a-z0-9]+)*$/;
const MAX_BYTES = 35 * 1024 * 1024;

let cat;
try {
  cat = JSON.parse(fs.readFileSync(path.join(here, 'catalog.json'), 'utf8'));
} catch (e) {
  console.error('catalog.json okunamadı/ayrıştırılamadı: ' + e.message);
  process.exit(1);
}

const isStr = (v) => typeof v === 'string' && v.trim().length > 0;
const isNum = (v) => typeof v === 'number' && Number.isFinite(v);
const tri = (v, where) => {
  if (!v || typeof v !== 'object') return err(`${where}: üç dilli nesne yok`);
  for (const l of LANGS) if (!isStr(v[l])) err(`${where}.${l} boş`);
};
const unique = (arr, f, what) => {
  const seen = new Set();
  for (const x of arr) {
    const k = f(x);
    if (seen.has(k)) err(`${what} tekrar ediyor: ${k}`);
    seen.add(k);
  }
  return seen;
};
const arr = (name) => {
  if (!Array.isArray(cat[name])) { err(`${name} dizi değil`); return []; }
  return cat[name];
};

const categories = arr('categories');
const suppliers = arr('suppliers');
const products = arr('products');
const buyers = arr('buyers');
const rfqs = arr('rfqs');
const convs = arr('conversations');

// sayım hedefleri
const expect = (n, got, what) => { if (got !== n) err(`${what}: ${n} bekleniyordu, ${got} var`); };
expect(12, categories.length, 'kategori');
expect(10, suppliers.length, 'tedarikçi');
expect(48, products.length, 'ürün');
expect(5, buyers.length, 'alıcı');
expect(8, rfqs.length, 'talep');
expect(4, convs.length, 'konuşma');

// kategoriler
const catSlugs = unique(categories, (c) => c.slug, 'kategori slug');
for (const c of categories) {
  const w = `kategori ${c.slug}`;
  if (!SLUG.test(c.slug || '')) err(`${w}: slug biçimi`);
  tri(c.name, `${w}.name`);
  if (!/^\d{2}$/.test(String(c.hs_chapter))) err(`${w}: hs_chapter 2 hane olmalı (${c.hs_chapter})`);
  else if (+c.hs_chapter < 1 || +c.hs_chapter > 97) err(`${w}: hs_chapter 01–97 aralığında değil`);
  if (!isNum(c.sort)) err(`${w}: sort sayı değil`);
  if (!isStr(c.image)) err(`${w}: image yok`);
}

// tedarikçiler
const supKeys = unique(suppliers, (s) => s.key, 'tedarikçi key');
unique(suppliers, (s) => s.slug, 'tedarikçi slug');
unique(suppliers, (s) => s.email, 'tedarikçi e-posta');
const verifCount = { verified: 0, pending: 0, none: 0 };
for (const s of suppliers) {
  const w = `tedarikçi ${s.key}`;
  if (!/^s([1-9]|10)$/.test(s.key || '')) err(`${w}: key s1…s10 olmalı`);
  if (!SLUG.test(s.slug || '')) err(`${w}: slug biçimi`);
  if (!/^[^@\s]+@trato\.test$/.test(s.email || '')) err(`${w}: e-posta @trato.test olmalı`);
  if (s.key === 's1' && s.email !== 'proveedor@trato.test') err('s1 e-postası proveedor@trato.test olmalı');
  if (s.key !== 's1' && s.email !== `${s.slug}@trato.test`) err(`${w}: e-posta <slug>@trato.test olmalı (${s.email})`);
  for (const f of ['contact_name', 'region', 'city']) if (!isStr(s[f])) err(`${w}: ${f} boş`);
  if (!isStr(s.name)) err(`${w}: name boş`);
  tri(s.about, `${w}.about`);
  if (!Number.isInteger(s.founded_year) || s.founded_year < 1950 || s.founded_year > 2026) err(`${w}: founded_year`);
  if (!Number.isInteger(s.export_since) || s.export_since < (s.founded_year || 0) || s.export_since > 2026) err(`${w}: export_since`);
  if (!EMP.includes(s.employees_range)) err(`${w}: employees_range`);
  if (!Array.isArray(s.certifications)) err(`${w}: certifications dizi değil`);
  if (!PORTS_TR.includes(s.main_port)) err(`${w}: main_port ${s.main_port}`);
  if (!VERIF.includes(s.verification)) err(`${w}: verification ${s.verification}`);
  else verifCount[s.verification]++;
  if (s.logo !== null) err(`${w}: logo null olmalı`);
}
if (verifCount.verified !== 7 || verifCount.pending !== 2 || verifCount.none !== 1)
  err(`doğrulama dağılımı 7/2/1 olmalı: ${JSON.stringify(verifCount)}`);

// alıcılar
const buyKeys = unique(buyers, (b) => b.key, 'alıcı key');
unique(buyers, (b) => b.slug, 'alıcı slug');
unique(buyers, (b) => b.email, 'alıcı e-posta');
for (const b of buyers) {
  const w = `alıcı ${b.key}`;
  if (!/^b[1-5]$/.test(b.key || '')) err(`${w}: key b1…b5`);
  if (!/^[^@\s]+@trato\.test$/.test(b.email || '')) err(`${w}: e-posta`);
  if (b.key === 'b1' && b.email !== 'comprador@trato.test') err('b1 e-postası comprador@trato.test olmalı');
  if (!SLUG.test(b.slug || '')) err(`${w}: slug`);
  for (const f of ['contact_name', 'name', 'region', 'city', 'about']) if (!isStr(b[f])) err(`${w}: ${f} boş`);
  if (typeof b.about !== 'string') err(`${w}: about düz metin olmalı`);
}

// ürünler
unique(products, (p) => p.slug, 'ürün slug');
const prodSlugs = new Set(products.map((p) => p.slug));
const perSup = {}; const perCat = {};
let twoImg = 0; const noImg = [];
let totalBytes = 0;
const fileSize = (rel) => {
  try { return fs.statSync(path.join(here, rel)).size; } catch { return -1; }
};
for (const p of products) {
  const w = `ürün ${p.slug}`;
  if (!SLUG.test(p.slug || '')) err(`${w}: slug biçimi`);
  if (!supKeys.has(p.supplier)) err(`${w}: bilinmeyen tedarikçi ${p.supplier}`);
  if (!catSlugs.has(p.category)) err(`${w}: bilinmeyen kategori ${p.category}`);
  perSup[p.supplier] = (perSup[p.supplier] || 0) + 1;
  perCat[p.category] = (perCat[p.category] || 0) + 1;
  tri(p.title, `${w}.title`); tri(p.description, `${w}.description`);
  if (!Array.isArray(p.specs) || p.specs.length < 3) err(`${w}: en az 3 özellik gerekir`);
  else p.specs.forEach((sp, i) => { tri(sp.k, `${w}.specs[${i}].k`); if (!isStr(sp.v)) err(`${w}.specs[${i}].v boş`); });
  if (!/^\d{6}$/.test(p.hs_code || '')) err(`${w}: hs_code 6 hane olmalı (${p.hs_code})`);
  else {
    if (+p.hs_code.slice(0, 2) < 1 || +p.hs_code.slice(0, 2) > 97) err(`${w}: hs_code fasıl aralığı`);
  }
  if (!UNITS.includes(p.unit)) err(`${w}: unit ${p.unit}`);
  if (!(isNum(p.moq) && p.moq > 0)) err(`${w}: moq`);
  const sup = suppliers.find((s) => s.key === p.supplier);
  if (sup && p.fob_port !== sup.main_port) err(`${w}: fob_port ${p.fob_port} ≠ tedarikçi limanı ${sup.main_port}`);
  if (!PORTS_TR.includes(p.fob_port)) err(`${w}: fob_port kodu`);
  if (!Number.isInteger(p.lead_time_days) || p.lead_time_days < 7 || p.lead_time_days > 60) err(`${w}: lead_time_days 7–60`);
  for (const f of ['units_per_carton', 'carton_cbm', 'carton_kg']) if (!(isNum(p[f]) && p[f] > 0)) err(`${w}: ${f} pozitif sayı olmalı`);
  if (isNum(p.carton_cbm) && isNum(p.carton_kg) && p.carton_kg > 0) {
    const dens = p.carton_kg / p.carton_cbm; // kg/m³
    if (dens > 2500) err(`${w}: koli yoğunluğu ${dens.toFixed(0)} kg/m³ gerçekçi değil`);
    if (dens < 15) err(`${w}: koli yoğunluğu ${dens.toFixed(0)} kg/m³ çok düşük`);
  }
  if (typeof p.sample_available !== 'boolean') err(`${w}: sample_available boolean değil`);
  const t = p.price_tiers;
  if (!Array.isArray(t) || t.length < 2 || t.length > 4) err(`${w}: 2–4 fiyat kademesi gerekir`);
  else {
    t.forEach((x, i) => {
      if (!(isNum(x.min_qty) && x.min_qty > 0)) err(`${w}: kademe ${i} min_qty`);
      if (!(isNum(x.unit_price_usd) && x.unit_price_usd > 0)) err(`${w}: kademe ${i} unit_price_usd`);
      if (i > 0 && !(x.min_qty > t[i - 1].min_qty)) err(`${w}: min_qty artan değil (kademe ${i})`);
      if (i > 0 && !(x.unit_price_usd < t[i - 1].unit_price_usd)) err(`${w}: fiyat azalan değil (kademe ${i})`);
    });
    if (t[0].min_qty !== p.moq) err(`${w}: ilk kademe min_qty (${t[0].min_qty}) ≠ moq (${p.moq})`);
  }
  if (!Array.isArray(p.images)) err(`${w}: images dizi değil`);
  else {
    if (p.images.length === 0) { noImg.push(p.slug); warn(`${w}: görsel yok`); }
    if (p.images.length >= 2) twoImg++;
    p.images.forEach((im, i) => {
      if (im !== `images/products/${p.slug}-${i + 1}.jpg`) err(`${w}: görsel adı beklenen kalıpta değil: ${im}`);
      const th = im.replace(/\.jpg$/, '-thumb.jpg');
      const a = fileSize(im), b = fileSize(th);
      if (a <= 0) err(`${w}: görsel dosyası yok/boş: ${im}`); else totalBytes += a;
      if (b <= 0) err(`${w}: thumb dosyası yok/boş: ${th}`); else totalBytes += b;
    });
  }
}
for (const c of categories) {
  if (perCat[c.slug] !== 4) err(`kategori ${c.slug}: 4 ürün olmalı, ${perCat[c.slug] || 0} var`);
  const a = fileSize(c.image), b = fileSize((c.image || '').replace(/\.jpg$/, '-thumb.jpg'));
  if (c.image !== `images/categories/${c.slug}.jpg`) err(`kategori ${c.slug}: image yolu`);
  if (a <= 0) err(`kategori ${c.slug}: kapak dosyası yok`); else totalBytes += a;
  if (b <= 0) err(`kategori ${c.slug}: kapak thumb yok`); else totalBytes += b;
}
for (const s of suppliers) {
  const n = perSup[s.key] || 0;
  if (n < 3 || n > 7) err(`tedarikçi ${s.key}: 3–7 ürün olmalı, ${n} var`);
}
if (twoImg < 14) err(`en az 14 ürün 2 görselli olmalı, ${twoImg} var`);

// diskteki görseller katalogda başvurulmayan dosya bırakmasın; toplam boyut
const walk = (d) => fs.existsSync(d) ? fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]) : [];
const diskFiles = walk(path.join(here, 'images'));
const diskBytes = diskFiles.reduce((a, f) => a + fs.statSync(f).size, 0);
if (diskBytes > MAX_BYTES) err(`seed/images toplamı ${(diskBytes / 1048576).toFixed(1)} MB > 35 MB`);
const referenced = new Set();
for (const p of products) for (const im of p.images || []) { referenced.add(im); referenced.add(im.replace(/\.jpg$/, '-thumb.jpg')); }
for (const c of categories) { referenced.add(c.image); referenced.add((c.image || '').replace(/\.jpg$/, '-thumb.jpg')); }
for (const f of diskFiles) {
  const rel = path.relative(here, f).split(path.sep).join('/');
  if (!referenced.has(rel)) warn(`kullanılmayan görsel dosyası: ${rel}`);
}

// credits.json
let credits = [];
try { credits = JSON.parse(fs.readFileSync(path.join(here, 'credits.json'), 'utf8')); } catch (e) { err('credits.json okunamadı: ' + e.message); }
const OK_LIC = /^(CC0|Public Domain|PDM|CC BY(-SA)? \d\.\d|Pixabay Content License$|Unsplash License$)/i;
const creditFiles = new Set();
for (const c of credits) {
  creditFiles.add(c.file);
  for (const f of ['file', 'title', 'author', 'license', 'license_url', 'source_url']) if (!isStr(c[f])) err(`credits: ${c.file || '?'} ${f} boş`);
  if (isStr(c.license) && !OK_LIC.test(c.license)) err(`credits: ${c.file} lisans kabul edilmiyor: ${c.license}`);
  if (/\b(NC|ND)\b/i.test(c.license || '')) err(`credits: ${c.file} NC/ND lisans`);
}
for (const f of referenced) {
  if (f.endsWith('-thumb.jpg')) continue;
  if (!creditFiles.has(f)) err(`credits.json'da kayıt yok: ${f}`);
}
for (const f of creditFiles) if (!referenced.has(f)) warn(`credits.json'da katalogda olmayan dosya: ${f}`);
if (!fs.existsSync(path.join(here, 'CREDITS.md'))) err('CREDITS.md yok');

// talepler
for (const [i, r] of rfqs.entries()) {
  const w = `talep #${i + 1}`;
  if (!buyKeys.has(r.buyer)) err(`${w}: bilinmeyen alıcı ${r.buyer}`);
  if (!catSlugs.has(r.category)) err(`${w}: bilinmeyen kategori ${r.category}`);
  if (!isStr(r.title) || !isStr(r.details)) err(`${w}: title/details boş`);
  if (r.lang !== 'es') err(`${w}: lang es olmalı`);
  for (const l of ['tr', 'en']) {
    if (!isStr(r.translations?.[l]?.title) || !isStr(r.translations?.[l]?.details)) err(`${w}: translations.${l} eksik`);
  }
  if (!(isNum(r.qty) && r.qty > 0)) err(`${w}: qty`);
  if (!UNITS.includes(r.unit)) err(`${w}: unit`);
  if (!(isNum(r.target_price_usd) && r.target_price_usd > 0)) err(`${w}: target_price_usd`);
  if (!PORTS_VE.includes(r.dest_port)) err(`${w}: dest_port ${r.dest_port}`);
  if (!Number.isInteger(r.needed_by_days) || r.needed_by_days < 1) err(`${w}: needed_by_days`);
}

// konuşmalar
const parties = { b1: 0, s1: 0 }; let b1s1 = false;
for (const [i, c] of convs.entries()) {
  const w = `konuşma #${i + 1}`;
  if (!buyKeys.has(c.buyer)) err(`${w}: bilinmeyen alıcı ${c.buyer}`);
  if (!supKeys.has(c.supplier)) err(`${w}: bilinmeyen tedarikçi ${c.supplier}`);
  if (c.buyer === 'b1') parties.b1++;
  if (c.supplier === 's1') parties.s1++;
  if (c.buyer === 'b1' && c.supplier === 's1') b1s1 = true;
  const ms = c.messages;
  if (!Array.isArray(ms) || ms.length < 6 || ms.length > 12) { err(`${w}: 6–12 mesaj olmalı`); continue; }
  let prev = Infinity;
  ms.forEach((m, j) => {
    const mw = `${w} mesaj ${j + 1}`;
    if (!['buyer', 'supplier'].includes(m.from)) err(`${mw}: from`);
    const wantLang = m.from === 'buyer' ? 'es' : 'tr';
    const otherLang = m.from === 'buyer' ? 'tr' : 'es';
    if (m.lang !== wantLang) err(`${mw}: lang ${wantLang} olmalı`);
    if (!isStr(m.body)) err(`${mw}: body boş`);
    if (!isStr(m.translations?.[otherLang])) err(`${mw}: translations.${otherLang} eksik`);
    if (!isNum(m.minutes_ago) || m.minutes_ago < 0) err(`${mw}: minutes_ago`);
    else { if (!(m.minutes_ago < prev)) err(`${mw}: minutes_ago azalan değil`); prev = m.minutes_ago; }
    if (m.product !== undefined && !prodSlugs.has(m.product)) err(`${mw}: bilinmeyen ürün ${m.product}`);
    if (j > 0 && ms[j - 1].from === m.from) warn(`${mw}: arka arkaya aynı taraf`);
  });
  const sup = suppliers.find((s) => s.key === c.supplier);
  for (const m of ms) if (m.product) {
    const pr = products.find((p) => p.slug === m.product);
    if (pr && pr.supplier !== c.supplier) err(`${w}: ürün ${m.product} bu tedarikçinin değil`);
  }
}
if (parties.b1 < 2) err('b1 en az 2 konuşmada olmalı');
if (parties.s1 < 2) err('s1 en az 2 konuşmada olmalı');
if (!b1s1) err('b1–s1 konuşması yok');

// özet
const mb = (n) => (n / 1048576).toFixed(2);
console.log(`kategori ${categories.length} · tedarikçi ${suppliers.length} · ürün ${products.length} · alıcı ${buyers.length} · talep ${rfqs.length} · konuşma ${convs.length}`);
console.log(`2 görselli ürün: ${twoImg} · görselsiz ürün: ${noImg.length}${noImg.length ? ' (' + noImg.join(', ') + ')' : ''}`);
console.log(`seed/images: ${diskFiles.length} dosya, ${mb(diskBytes)} MB`);
for (const w of warns) console.log('UYARI  ' + w);
if (errors.length) {
  for (const e of errors) console.log('HATA   ' + e);
  console.log(`\n${errors.length} hata`);
  process.exit(1);
}
console.log('\nTemiz: 0 hata');
