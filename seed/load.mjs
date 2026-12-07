#!/usr/bin/env node
// Trato · içerik yükleyici.
//
//   node seed/load.mjs            seed/catalog.json varsa onu, yoksa catalog.sample.json'u yükler
//   node seed/load.mjs --sample   her zaman catalog.sample.json
//   node seed/load.mjs --file x   belirtilen dosya
//
// `supabase db reset` sonrası çalıştırılır; tekrar çalıştırılabilir (idempotent):
// kullanıcılar e-postayla, kategori/ürün/şirket slug'la eşlenir, mesajlar sabit client_id'li,
// senaryo (teklif/sipariş) yalnız bir kez kurulur.
// Bağlantı: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, SUPABASE_ANON_KEY ortam değişkenleri;
// yoksa `supabase status -o json` çıktısından okunur.

import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import { execSync, execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { createClient } from '@supabase/supabase-js';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
// Demo hesap şifresi: yerelde sabit; yerel olmayan hedefte SEED_PASSWORD zorunlu (aşağıda denetlenir).
const LOCAL_PASSWORD = 'Trato2026!';
const DAY = 86400000;

// ───────────────────────── bağlantı ─────────────────────────

function readStatus() {
  try {
    const out = execSync('supabase status -o json', {
      cwd: root,
      stdio: ['ignore', 'pipe', 'ignore'],
      env: { ...process.env, PATH: `${process.env.HOME}/.orbstack/bin:${process.env.HOME}/.local/bin:/opt/homebrew/bin:${process.env.PATH}` },
    }).toString();
    return JSON.parse(out.slice(out.indexOf('{')));
  } catch {
    return {};
  }
}

const st = (!process.env.SUPABASE_SERVICE_ROLE_KEY || !process.env.SUPABASE_ANON_KEY) ? readStatus() : {};
const URL_ = process.env.SUPABASE_URL || st.API_URL || 'http://127.0.0.1:59321';
const SERVICE = process.env.SUPABASE_SERVICE_ROLE_KEY || st.SERVICE_ROLE_KEY;
const ANON = process.env.SUPABASE_ANON_KEY || st.ANON_KEY;
const IS_LOCAL = /\/\/(127\.0\.0\.1|localhost)(:|\/|$)/.test(URL_);
const PASSWORD = process.env.SEED_PASSWORD || (IS_LOCAL ? LOCAL_PASSWORD : null);
if (!PASSWORD) {
  console.error('Yerel olmayan hedefe yükleme: herkesçe bilinen demo şifresi kullanılamaz. SEED_PASSWORD=… verin.');
  process.exit(2);
}
if (!SERVICE || !ANON) {
  console.error('Anahtarlar bulunamadı: SUPABASE_SERVICE_ROLE_KEY / SUPABASE_ANON_KEY verin ya da `supabase start` çalıştırın.');
  process.exit(1);
}
const opts = { auth: { persistSession: false, autoRefreshToken: false } };
const admin = createClient(URL_, SERVICE, opts);

// ───────────────────────── yardımcılar ─────────────────────────

const args = process.argv.slice(2);
let catalogFile = path.join(here, 'catalog.json');
if (args.includes('--sample') || !fs.existsSync(catalogFile)) catalogFile = path.join(here, 'catalog.sample.json');
const fi = args.indexOf('--file');
if (fi >= 0 && args[fi + 1]) catalogFile = path.resolve(args[fi + 1]);
const cat = JSON.parse(fs.readFileSync(catalogFile, 'utf8'));
for (const k of ['categories', 'suppliers', 'products', 'buyers', 'rfqs', 'conversations']) cat[k] ??= [];

const log = (...a) => console.log(...a);

// Görsel lisansları: seed/credits.json → [{file, title, author, license, license_url, source_url}]
const credits = new Map();
try {
  for (const c of JSON.parse(fs.readFileSync(path.join(here, 'credits.json'), 'utf8'))) {
    const { file, ...rest } = c;
    if (file) credits.set(file, rest);
  }
} catch { /* credits.json yoksa lisanssız yüklenir */ }
const warnings = [];
const warn = (m) => { warnings.push(m); console.warn('  ! ' + m); };

function must(res, what) {
  if (res.error) {
    const e = new Error(`${what}: ${res.error.message || JSON.stringify(res.error)}`);
    e.cause = res.error;
    throw e;
  }
  return res.data;
}

// Sabit (deterministik) uuid: tekrar çalıştırmada aynı mesaj aynı client_id'yi alır.
function stableUuid(s) {
  const h = crypto.createHash('sha1').update('trato:' + s).digest('hex');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-5${h.slice(13, 16)}-a${h.slice(17, 20)}-${h.slice(20, 32)}`;
}
const tri = (v) => (v && typeof v === 'object') ? v : (typeof v === 'string' && v ? { es: v } : {});
const isoDaysAgo = (d) => new Date(Date.now() - d * DAY).toISOString();
const dateIn = (d) => new Date(Date.now() + d * DAY).toISOString().slice(0, 10);
const mime = (f) => ({ '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.png': 'image/png', '.webp': 'image/webp', '.svg': 'image/svg+xml' })[path.extname(f).toLowerCase()] || 'application/octet-stream';
const thumbOf = (p) => p.replace(/(\.[a-z0-9]+)$/i, '-thumb$1');

// ───────────────────────── görsel sıkıştırma ─────────────────────────
// Düşük bant: tam boy uzun kenar ≤1280 px ve ≤~180 KB, küçük ≤360 px ve ≤~25 KB.
// macOS `sips` ile geçici klasörde üretilir (seed/images değişmez); sips yoksa özgün dosya.
const IMG_FULL = { edge: 1280, bytes: 180 * 1024 };
const IMG_THUMB = { edge: 360, bytes: 25 * 1024 };
const QUALITIES = [82, 74, 66, 58, 50, 42, 35];
let tmpDir = null;
const hasSips = (() => { try { execFileSync('which', ['sips'], { stdio: 'ignore' }); return true; } catch { return false; } })();
const imgStats = { full: [], thumb: [] };

function optimize(src, spec) {
  const orig = { buf: fs.readFileSync(src), type: mime(src) };
  if (!hasSips || !/\.(jpe?g|png|webp)$/i.test(src)) return orig;
  tmpDir ??= fs.mkdtempSync(path.join(os.tmpdir(), 'trato-img-'));
  const out = path.join(tmpDir, crypto.randomUUID() + '.jpg');
  let w = 0, h = 0;
  try {
    const info = execFileSync('sips', ['-g', 'pixelWidth', '-g', 'pixelHeight', src]).toString();
    w = Number(/pixelWidth: (\d+)/.exec(info)?.[1] ?? 0); h = Number(/pixelHeight: (\d+)/.exec(info)?.[1] ?? 0);
  } catch { return orig; }
  const needsResize = Math.max(w, h) > spec.edge;
  if (!needsResize && orig.buf.length <= spec.bytes) return orig;   // zaten küçük: yeniden kodlama yok
  // Önce kaliteyi kademeli düşür; en düşük kalitede de hedef aşılıyorsa kenarı %80'e indirip yinele.
  let best = null;
  let resized = needsResize;
  outer:
  for (const edge of [spec.edge, Math.round(spec.edge * 0.8)]) {
    for (const q of QUALITIES) {
      const args = ['-s', 'format', 'jpeg', '-s', 'formatOptions', String(q)];
      if (Math.max(w, h) > edge) { args.push('-Z', String(edge)); resized = true; }
      try { execFileSync('sips', [...args, src, '--out', out], { stdio: 'ignore' }); } catch { break outer; }
      best = fs.readFileSync(out);
      if (best.length <= spec.bytes) break outer;               // hedefe inildi
    }
  }
  try { fs.rmSync(out, { force: true }); } catch {}
  return best && (resized || best.length < orig.buf.length) ? { buf: best, type: 'image/jpeg' } : orig;
}

async function upload(bucket, dest, rel, spec = IMG_FULL) {
  const src = path.join(here, rel);
  if (!fs.existsSync(src)) { warn(`görsel yok: ${rel}`); return false; }
  const { buf, type } = optimize(src, spec);
  (spec === IMG_THUMB ? imgStats.thumb : imgStats.full).push(buf.length);
  const res = await admin.storage.from(bucket).upload(dest, buf, { contentType: type, upsert: true });
  if (res.error) { warn(`yükleme hatası ${bucket}/${dest}: ${res.error.message}`); return false; }
  return true;
}

// Görsel + -thumb sürümü; ana görsel yüklendiyse depodaki yolu döndürür.
async function uploadPair(bucket, prefix, rel) {
  if (!rel) return null;
  const base = path.basename(rel);
  const ok = await upload(bucket, `${prefix}/${base}`, rel);
  if (!ok) return null;
  const t = thumbOf(rel);
  // Küçük sürüm: varsa kendi -thumb dosyasından, yoksa ana görselden üretilir.
  if (fs.existsSync(path.join(here, t))) await upload(bucket, `${prefix}/${path.basename(t)}`, t, IMG_THUMB);
  else if (hasSips) await upload(bucket, `${prefix}/${path.basename(t)}`, rel, IMG_THUMB);
  else warn(`küçük sürüm yok: ${t}`);
  return `${prefix}/${base}`;
}

// ───────────────────────── kullanıcılar ─────────────────────────

const usersByEmail = new Map();
async function loadUsers() {
  for (let page = 1; ; page++) {
    const data = must(await admin.auth.admin.listUsers({ page, perPage: 1000 }), 'listUsers');
    for (const u of data.users) usersByEmail.set(u.email.toLowerCase(), u);
    if (data.users.length < 1000) break;
  }
}
async function ensureUser(email, fullName) {
  const key = email.toLowerCase();
  if (usersByEmail.has(key)) return usersByEmail.get(key).id;
  const data = must(await admin.auth.admin.createUser({
    email, password: PASSWORD, email_confirm: true, user_metadata: { full_name: fullName },
  }), `createUser ${email}`);
  usersByEmail.set(key, data.user);
  return data.user.id;
}

const sessions = new Map();
async function as(email) {
  if (sessions.has(email)) return sessions.get(email);
  const c = createClient(URL_, ANON, opts);
  must(await c.auth.signInWithPassword({ email, password: PASSWORD }), `giriş ${email}`);
  sessions.set(email, c);
  return c;
}
async function rpc(client, fn, params, what = fn) {
  return must(await client.rpc(fn, params), what);
}

// ───────────────────────── 1. kategoriler ─────────────────────────

const categoryId = new Map();
async function loadCategories() {
  for (const c of cat.categories) {
    const image_path = c.image ? (await uploadPair('catalog', 'categories', c.image)) : null;
    const row = { slug: c.slug, name: tri(c.name), hs_chapter: c.hs_chapter ?? null, sort: c.sort ?? 0 };
    if (image_path) { row.image_path = image_path; row.image_credit = credits.get(c.image) ?? null; }
    const data = must(await admin.from('categories').upsert(row, { onConflict: 'slug' }).select('id,slug').single(), `kategori ${c.slug}`);
    categoryId.set(c.slug, data.id);
  }
  log(`kategoriler: ${cat.categories.length}`);
}

// ───────────────────────── 2. şirketler ─────────────────────────

const company = new Map(); // key → {id, email, owner}
async function loadCompany(c, role) {
  const uid = await ensureUser(c.email, c.contact_name);
  const { data: prof } = await admin.from('profiles').select('id').eq('id', uid).maybeSingle();
  if (!prof) {
    // Gerçek akış: kullanıcı olarak oturum aç, kayıt tamamlama RPC'si.
    const cl = await as(c.email);
    await rpc(cl, 'complete_onboarding', {
      p_role: role, p_full_name: c.contact_name ?? '', p_company_name: c.name,
      p_region: c.region ?? null, p_city: c.city ?? null, p_phone: c.phone ?? null,
      p_locale: role === 'supplier' ? 'tr' : 'es',
    }, `complete_onboarding ${c.email}`);
  }
  const co = must(await admin.from('companies').select('id,slug').eq('owner_id', uid).single(), `şirket ${c.email}`);

  const patch = {
    name: c.name, region: c.region ?? null, city: c.city ?? null, about: tri(c.about),
    founded_year: c.founded_year ?? null, employees_range: c.employees_range ?? null,
    export_since: c.export_since ?? null, certifications: c.certifications ?? [],
    website: c.website ?? null,
  };
  if (c.main_port) patch.main_port = c.main_port;
  if (c.slug && c.slug !== co.slug) {
    const { data: clash } = await admin.from('companies').select('id').eq('slug', c.slug).maybeSingle();
    if (!clash) patch.slug = c.slug; else if (clash.id !== co.id) warn(`slug çakışması: ${c.slug}`);
  }
  if (role === 'supplier') {
    const v = c.verification ?? 'none';
    patch.verification = v;
    patch.verified_at = v === 'verified' ? isoDaysAgo(90) : null;
  } else {
    patch.verification = c.verification ?? 'verified';
    patch.verified_at = patch.verification === 'verified' ? isoDaysAgo(30) : null;
  }
  if (c.logo) {
    const p = await uploadPair('company', co.id, c.logo);
    if (p) patch.logo_path = p;
  }
  if (c.cover) {
    const p = await uploadPair('company', co.id, c.cover);
    if (p) patch.cover_path = p;
  }
  must(await admin.from('companies').update(patch).eq('id', co.id), `şirket güncelle ${c.email}`);
  if (c.phone || c.whatsapp) {
    must(await admin.from('profiles').update({ phone: c.phone ?? null, whatsapp: c.whatsapp ?? c.phone ?? null }).eq('id', uid), 'profil');
  }
  company.set(c.key, { id: co.id, email: c.email, owner: uid, role });
}

// ───────────────────────── 3. ürünler ─────────────────────────

const productBySlug = new Map(); // slug → row
async function loadProducts() {
  let n = 0;
  for (const p of cat.products) {
    const sup = company.get(p.supplier);
    const catId = categoryId.get(p.category);
    if (!sup) { warn(`ürün ${p.slug}: tedarikçi yok (${p.supplier})`); continue; }
    if (!catId) { warn(`ürün ${p.slug}: kategori yok (${p.category})`); continue; }
    const row = {
      company_id: sup.id, category_id: catId, slug: p.slug, title: tri(p.title), description: tri(p.description),
      specs: p.specs ?? [], hs_code: p.hs_code ?? null, unit: p.unit ?? 'pcs', moq: p.moq,
      fob_port: p.fob_port ?? 'TRMER', lead_time_days: p.lead_time_days ?? 30,
      units_per_carton: p.units_per_carton ?? null, carton_cbm: p.carton_cbm ?? null, carton_kg: p.carton_kg ?? null,
      sample_available: !!p.sample_available, status: p.status ?? 'active',
    };
    const prod = must(await admin.from('products').upsert(row, { onConflict: 'slug' }).select('*').single(), `ürün ${p.slug}`);
    productBySlug.set(p.slug, prod);

    must(await admin.from('price_tiers').delete().eq('product_id', prod.id), 'kademe sil');
    const tiers = (p.price_tiers ?? []).map((t) => ({ product_id: prod.id, min_qty: t.min_qty, unit_price_usd: t.unit_price_usd }));
    if (tiers.length) must(await admin.from('price_tiers').insert(tiers), `kademe ${p.slug}`);

    const imgs = [];
    for (const [i, rel] of (p.images ?? []).entries()) {
      const pth = await uploadPair('catalog', sup.id, rel);
      if (pth) imgs.push({ product_id: prod.id, path: pth, sort: i, credit: credits.get(rel) ?? null });
    }
    must(await admin.from('product_images').delete().eq('product_id', prod.id), 'görsel sil');
    if (imgs.length) must(await admin.from('product_images').insert(imgs), `görsel ${p.slug}`);
    n++;
  }
  log(`ürünler: ${n}`);
}

// ───────────────────────── 4. talepler ─────────────────────────

async function loadRfqs() {
  let n = 0;
  for (const [i, r] of cat.rfqs.entries()) {
    const b = company.get(r.buyer);
    if (!b) { warn(`talep: alıcı yok (${r.buyer})`); continue; }
    const { data: existing } = await admin.from('rfqs').select('id').eq('buyer_company_id', b.id).eq('title', r.title).maybeSingle();
    let id = existing?.id;
    if (!id) {
      // Gerçek akış: alıcı olarak tabloya ekleme (RLS insert politikası).
      const cl = await as(b.email);
      const row = must(await cl.from('rfqs').insert({
        buyer_company_id: b.id, category_id: r.category ? categoryId.get(r.category) ?? null : null,
        title: r.title, details: r.details ?? '', lang: r.lang ?? 'es', qty: r.qty, unit: r.unit ?? 'pcs',
        target_price_usd: r.target_price_usd ?? null, dest_port: r.dest_port ?? 'VELAG',
        needed_by: r.needed_by_days ? dateIn(r.needed_by_days) : null,
      }).select('id').single(), `talep ${r.title}`);
      id = row.id;
      // Çeviri sütunu istemciye kapalı (web /api/translate service role ile yazar).
      must(await admin.from('rfqs').update({
        translations: r.translations ?? {}, created_at: new Date(Date.now() - (i + 1) * 7 * 3600e3).toISOString(),
      }).eq('id', id), 'talep çeviri');
    }
    r._id = id;
    n++;
  }
  log(`talepler: ${n}`);
}

// ───────────────────────── 5. konuşmalar ─────────────────────────

const conversationId = new Map(); // `${buyer}|${supplier}` → id
async function conversation(buyerKey, supplierKey) {
  const k = `${buyerKey}|${supplierKey}`;
  if (conversationId.has(k)) return conversationId.get(k);
  const b = company.get(buyerKey), s = company.get(supplierKey);
  const id = await rpc(await as(b.email), 'start_conversation', { p_supplier_company: s.id }, `start_conversation ${k}`);
  conversationId.set(k, id);
  return id;
}

async function loadConversations() {
  let n = 0;
  for (const cv of cat.conversations) {
    const b = company.get(cv.buyer), s = company.get(cv.supplier);
    if (!b || !s) { warn(`konuşma: taraf yok (${cv.buyer}/${cv.supplier})`); continue; }
    const conv = await conversation(cv.buyer, cv.supplier);
    const msgs = [...cv.messages].map((m, i) => ({ m, i }))
      .sort((a, z) => (z.m.minutes_ago ?? 0) - (a.m.minutes_ago ?? 0) || a.i - z.i);
    for (const { m, i } of msgs) {
      const product = m.product ? productBySlug.get(m.product) : null;
      if (m.product && !product) warn(`mesaj: ürün yok (${m.product})`);
      const row = {
        conversation_id: conv,
        sender_id: m.from === 'buyer' ? b.owner : s.owner,
        kind: product && !m.body ? 'product' : 'text',
        body: m.body ?? '', lang: m.lang ?? (m.from === 'buyer' ? 'es' : 'tr'),
        translations: m.translations ?? {}, product_id: product?.id ?? null,
        client_id: stableUuid(`${cv.buyer}|${cv.supplier}|${i}`),
        created_at: new Date(Date.now() - (m.minutes_ago ?? 0) * 60000).toISOString(),
      };
      // Geçmişe tarihli mesaj RPC ile yazılamaz (created_at = now()); service role ile eklenir.
      must(await admin.from('messages').upsert(row, { onConflict: 'conversation_id,client_id', ignoreDuplicates: true }), 'mesaj');
      n++;
    }
  }
  log(`mesajlar: ${n}`);
}

// ───────────────────────── 6. senaryo ─────────────────────────

const firstProduct = (supKey, skip = 0) => {
  const list = cat.products.filter((p) => p.supplier === supKey && productBySlug.has(p.slug) && (p.price_tiers ?? []).length);
  return list.length ? productBySlug.get(list[Math.min(skip, list.length - 1)].slug) : null;
};
const tierPrice = (slug, qty) => {
  const p = cat.products.find((x) => x.slug === slug);
  const tiers = [...(p?.price_tiers ?? [])].sort((a, z) => a.min_qty - z.min_qty);
  let price = tiers[0]?.unit_price_usd ?? 1;
  for (const t of tiers) if (t.min_qty <= qty) price = t.unit_price_usd;
  return price;
};
const title = (prod, lang = 'es') => prod.title?.[lang] || prod.title?.es || prod.slug;

async function quote(supKey, buyerKey, { product, mult = 1, discount = 0, valid = 14, rfq = null, incoterm = 'FOB', dest = 'VELAG', terms, notes = '' }) {
  const conv = await conversation(buyerKey, supKey);
  const s = company.get(supKey);
  const qty = Number(product.moq) * mult;
  const price = Math.round(tierPrice(product.slug, qty) * (1 - discount) * 10000) / 10000;
  const id = await rpc(await as(s.email), 'send_quote', {
    p_conversation: conv,
    p_quote: {
      incoterm, origin_port: product.fob_port, dest_port: dest, lead_time_days: product.lead_time_days,
      valid_until: dateIn(valid), payment_terms: terms ?? '30% anticipo, 70% contra copia del B/L',
      notes, freight_usd: 0, rfq_id: rfq,
    },
    p_items: [{ product_id: product.id, description: title(product), qty, unit: product.unit, unit_price_usd: price }],
  }, `send_quote ${supKey}->${buyerKey}`);
  return { id, conv };
}

async function runOrder(orderId, buyerEmail, supEmail, upTo, extra = {}) {
  const sup = await as(supEmail), buy = await as(buyerEmail);
  const seq = ['proforma_sent', 'payment', 'in_production', 'ready_to_ship', 'shipped', 'in_customs', 'delivered'];
  for (const step of seq) {
    if (step === 'payment') {
      const { data: ord } = await admin.from('orders').select('total_usd').eq('id', orderId).single();
      const pay = await rpc(buy, 'report_payment', {
        p_order: orderId, p_method: extra.method ?? 'zelle', p_amount_usd: Number(ord.total_usd),
        p_reference: extra.reference ?? 'ZL-48213977', p_proof_path: null,
      });
      await rpc(sup, 'confirm_payment', { p_payment: pay });
    } else if (step === 'delivered') {
      await rpc(buy, 'advance_order', { p_order: orderId, p_status: 'delivered', p_note: 'Mercancía recibida en depósito.' });
    } else {
      const p = { p_order: orderId, p_status: step, p_note: extra.notes?.[step] ?? '' };
      if (step === 'shipped') { p.p_vessel = extra.vessel ?? 'MSC Adelaide'; p.p_bl_number = extra.bl ?? 'MEDUMR123456'; }
      await rpc(sup, 'advance_order', p, `advance_order ${step}`);
    }
    if (step === upTo) break;
  }
}

// Geçmişe tarihleme: sipariş olaylarını `startDaysAgo`dan bugüne doğru yayar.
async function backdateOrder(orderId, quoteId, startDaysAgo, spanDays) {
  const events = must(await admin.from('order_events').select('id,created_at').eq('order_id', orderId).order('created_at'), 'olaylar');
  const n = events.length;
  const t0 = Date.now() - startDaysAgo * DAY;
  const stepMs = n > 1 ? (spanDays * DAY) / (n - 1) : 0;
  const tq = new Date(t0 - 2 * DAY).toISOString();
  must(await admin.from('quotes').update({ created_at: tq, responded_at: new Date(t0).toISOString() }).eq('id', quoteId), 'teklif tarihi');
  must(await admin.from('orders').update({ created_at: new Date(t0).toISOString() }).eq('id', orderId), 'sipariş tarihi');
  must(await admin.from('messages').update({ created_at: tq }).eq('quote_id', quoteId).eq('kind', 'quote'), 'teklif mesajı tarihi');
  const sysMsgs = must(await admin.from('messages').select('id,system_event').eq('quote_id', quoteId).eq('kind', 'system').order('created_at'), 'sistem mesajları');
  for (const [i, ev] of events.entries()) {
    const at = new Date(t0 + i * stepMs).toISOString();
    must(await admin.from('order_events').update({ created_at: at }).eq('id', ev.id), 'olay tarihi');
    // i. olay ↔ i. sistem mesajı (quote_accepted = confirmed)
    if (sysMsgs[i]) must(await admin.from('messages').update({ created_at: at }).eq('id', sysMsgs[i].id), 'sistem mesajı tarihi');
  }
  const pays = must(await admin.from('payments').select('id').eq('order_id', orderId), 'ödemeler');
  for (const p of pays) {
    const at = new Date(t0 + 2 * stepMs).toISOString();
    must(await admin.from('payments').update({ reported_at: at, confirmed_at: new Date(t0 + 3 * stepMs).toISOString() }).eq('id', p.id), 'ödeme tarihi');
  }
}

async function scenario() {
  const sKeys = cat.suppliers.map((s) => s.key).filter((k) => company.has(k));
  const bKeys = cat.buyers.map((b) => b.key).filter((k) => company.has(k));
  const S1 = cat.suppliers.find((s) => s.email === 'proveedor@trato.test')?.key ?? sKeys[0];
  const B1 = cat.buyers.find((b) => b.email === 'comprador@trato.test')?.key ?? bKeys[0];
  const S2 = sKeys.find((k) => k !== S1) ?? S1;
  const B2 = bKeys.find((k) => k !== B1) ?? B1;
  const others = bKeys.filter((k) => k !== B1 && k !== B2);
  const B3 = others[0] ?? B2, B4 = others[1] ?? B3, B5 = others[2] ?? B4;
  const s1 = company.get(S1), s2 = company.get(S2), b1 = company.get(B1), b2 = company.get(B2);

  const conv11 = await conversation(B1, S1);
  const { count } = await admin.from('quotes').select('id', { count: 'exact', head: true }).eq('conversation_id', conv11);
  const p1 = firstProduct(S1, 0), p1b = firstProduct(S1, 1) ?? p1;
  // Konteynere bağlanacak sipariş: paketleme verisi olan bir ürün (m³ hesaplanabilsin).
  const p1c = productBySlug.get(cat.products.find((p) => p.supplier === S1 && productBySlug.has(p.slug)
    && p.units_per_carton && p.carton_cbm && (p.price_tiers ?? []).length
    && ![p1?.slug, p1b?.slug].includes(p.slug))?.slug) ?? p1;
  const p2 = firstProduct(S2, 0);
  if (!p1 || !p2) { warn('senaryo: fiyatlı ürün yok, atlandı'); return; }

  if (count > 0) {
    log('senaryo: teklifler zaten var, atlandı');
  } else {
    // a) S2 → B1: reddedilen teklif
    const qd = await quote(S2, B1, { product: p2, mult: 1, notes: 'Precio sujeto a confirmación de materia prima.' });
    await rpc(await as(b1.email), 'respond_quote', { p_quote: qd.id, p_accept: false });

    // b) S1 → B2: teslim edilmiş sipariş + değerlendirme
    const q2 = await quote(S1, B2, { product: p1b, mult: 2, discount: 0.02 });
    const o2 = await rpc(await as(b2.email), 'respond_quote', { p_quote: q2.id, p_accept: true });
    await runOrder(o2, b2.email, s1.email, 'delivered', { method: 'wire', reference: 'BANESCO-PA 77120', vessel: 'MSC Lorena', bl: 'MEDUMR904417' });
    await rpc(await as(b2.email), 'submit_review', { p_order: o2, p_rating: 5, p_comment: 'Llegó completo y bien embalado. Cumplieron la fecha de embarque.' });
    await backdateOrder(o2, q2.id, 75, 62);

    // c) S2 → B1: teslim edilmiş sipariş + değerlendirme (alıcı panelinde de görünsün)
    if (S2 !== S1) {
      const q4 = await quote(S2, B1, { product: p2, mult: 1 });
      const o4 = await rpc(await as(b1.email), 'respond_quote', { p_quote: q4.id, p_accept: true });
      await runOrder(o4, b1.email, s2.email, 'delivered', { method: 'usdt', reference: 'TRC20 9f3a…e21c', vessel: 'CMA CGM Tage', bl: 'CMDUMRS0081234' });
      await rpc(await as(b1.email), 'submit_review', { p_order: o4, p_rating: 4, p_comment: 'Buena calidad. El embarque salió una semana después de lo acordado.' });
      await backdateOrder(o4, q4.id, 95, 70);
    }

    // d) S1 → B1: kabul → sipariş, shipped'e kadar (onaylı ödemeyle)
    const q1 = await quote(S1, B1, { product: p1, mult: 3, discount: 0.03, notes: 'Incluye etiquetado en español.' });
    const o1 = await rpc(await as(b1.email), 'respond_quote', { p_quote: q1.id, p_accept: true });
    await runOrder(o1, b1.email, s1.email, 'shipped', {
      method: 'zelle', reference: 'ZL-48213977', vessel: 'MSC Adelaide', bl: 'MEDUMR123456',
      notes: { proforma_sent: 'Proforma PI-2026-118 adjunta.', in_production: 'Producción iniciada.', ready_to_ship: 'Carga lista en almacén de Mersin.' },
    });
    await backdateOrder(o1, q1.id, 28, 26);

    // e) S1 → B1: kabul → sipariş (proforma bekleniyor)
    const q3 = await quote(S1, B1, { product: p1c, mult: 1 });
    const o3 = await rpc(await as(b1.email), 'respond_quote', { p_quote: q3.id, p_accept: true });
    await rpc(await as(s1.email), 'advance_order', { p_order: o3, p_status: 'proforma_sent', p_note: 'Proforma PI-2026-131.' });
    await backdateOrder(o3, q3.id, 4, 2);

    // f) S1 → B1: bekleyen teklif (açık talebe yanıt, varsa)
    const rfq = cat.rfqs.find((r) => r.buyer === B1 && r._id);
    if (rfq) await rpc(await as(s1.email), 'start_conversation_from_rfq', { p_rfq: rfq._id });
    await quote(S1, B1, { product: p1, mult: 10, discount: 0.06, valid: 10, rfq: rfq?._id ?? null, dest: rfq?.dest_port ?? 'VELAG',
      notes: 'Para un contenedor 40HC completo; marca propia desde el segundo pedido.' });
  }
}

// ───────────────────────── çalıştır ─────────────────────────

const t0 = Date.now();
log(`katalog: ${path.relative(root, catalogFile)} · ${URL_}`);
await loadUsers();
await ensureUser('admin@trato.test', 'Trato Admin'); // seed.sql oluşturur; yoksa burada
await loadCategories();
for (const s of cat.suppliers) await loadCompany(s, 'supplier');
for (const b of cat.buyers) await loadCompany(b, 'buyer');
log(`şirketler: ${cat.suppliers.length} tedarikçi, ${cat.buyers.length} alıcı`);
await loadProducts();
await loadRfqs();
await loadConversations();
await scenario();
const nConv = must(await admin.rpc('refresh_conversation_stats', { p_conversation: null }), 'refresh_conversation_stats');
log(`konuşma sayaçları yenilendi: ${nConv}`);

// Özet
const countOf = async (t) => (await admin.from(t).select('*', { count: 'exact', head: true })).count;
const summary = {};
for (const t of ['companies', 'products', 'rfqs', 'conversations', 'messages', 'quotes', 'orders', 'payments', 'reviews', 'notifications']) {
  summary[t] = await countOf(t);
}
log('özet:', JSON.stringify(summary));
if (warnings.length) log(`uyarı: ${warnings.length} (görsel eksikleri dahil)`);
const avg = (a) => a.length ? Math.round(a.reduce((x, y) => x + y, 0) / a.length / 1024) : 0;
if (imgStats.full.length || imgStats.thumb.length) {
  log(`görseller: ${imgStats.full.length} tam boy (ort. ${avg(imgStats.full)} KB, en büyük ${Math.round(Math.max(...imgStats.full, 0) / 1024)} KB), `
    + `${imgStats.thumb.length} küçük (ort. ${avg(imgStats.thumb)} KB, en büyük ${Math.round(Math.max(...imgStats.thumb, 0) / 1024)} KB)${hasSips ? '' : ' — sips yok, özgün dosyalar'}`);
}
if (tmpDir) fs.rmSync(tmpDir, { recursive: true, force: true });
log(`bitti (${((Date.now() - t0) / 1000).toFixed(1)} sn)`);
