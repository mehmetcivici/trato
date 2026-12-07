#!/usr/bin/env node
// Trato · araştırma verisinden referans oran tohumu üretir.
//   node tool/gen-reference-seed.mjs  →  supabase/seed_rates.sql
// Girdi: docs/research/duty_rates.json, docs/research/freight.json ve aşağıdaki HS_PREFIXES
// (docs/research/venezuela-ithalat.md §1.3 ve §3.2'de alt kalem düzeyinde AÇIKÇA geçen oranlar;
// "çoğunlukla" denenler confidence 'low'; aralık verilip tek oran verilmeyenler alınmadı).

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const duty = JSON.parse(fs.readFileSync(path.join(root, 'docs/research/duty_rates.json'), 'utf8'));
const freight = JSON.parse(fs.readFileSync(path.join(root, 'docs/research/freight.json'), 'utf8'));

const SRC_TARIFF = 'Arancel de Aduanas, Decreto 4.944 (GO 6.804 Ext., 25-04-2024) + Ex.AEC Decreto 5.103 (GO 6.890 Ext., 06-03-2025); Decreto 5.198 (2026) uygulanamadı. docs/research/venezuela-ithalat.md';

// [önek, oran, aralık_alt, aralık_üst, güven, tr açıklama]
const HS_PREFIXES = [
  ['040390', 40, 40, 40, 'medium', 'süt tozu (0403.90), Ex.AEC 40 (Decreto 5.103)'],
  ['0902',   30, 30, 30, 'medium', 'çay'],
  ['1006',   40, 40, 40, 'medium', 'pirinç, Ex.AEC 40 (Decreto 5.103)'],
  ['1101',   20, 20, 20, 'medium', 'buğday unu'],
  ['1507',   20, 20, 20, 'low',    'soya yağı (çoğunlukla 20)'],
  ['1509',   10, 10, 10, 'medium', 'zeytinyağı'],
  ['1512',   20, 20, 20, 'low',    'ayçiçeği yağı (çoğunlukla 20)'],
  ['1701',   40, 40, 40, 'medium', 'şeker, Ex.AEC 40 (Decreto 5.103)'],
  ['1806',   24, 24, 24, 'medium', 'çikolata ve kakaolu müstahzarlar'],
  ['1902',   40, 40, 40, 'medium', 'makarna, Ex.AEC 40 (Decreto 5.103, Mart 2025; önceki 20)'],
  ['1905',   20, 20, 40, 'medium', 'bisküvi/gofret 20; 1905.31 40'],
  ['190531', 40, 40, 40, 'medium', 'tatlı bisküvi (1905.31)'],
  ['2103',   20, 20, 40, 'low',    'sos/çeşni çoğunlukla 20, 4 kalem 40'],
  ['2202',   20, 20, 40, 'low',    'gazlı içecek/meyve suyu 20, bazı alt kalemler 40'],
  ['220210', 40, 40, 40, 'medium', 'şekerli/aromalı sular (2202.10)'],
  ['2523',    4,  4,  4, 'medium', 'çimento'],
  ['3303',   18, 18, 18, 'medium', 'parfüm (3303)'],
  ['3304',   18, 18, 18, 'medium', 'makyaj/cilt bakımı (3304)'],
  ['3305',   18, 18, 18, 'medium', 'saç ürünleri (3305)'],
  ['3306',   18, 18, 18, 'medium', 'ağız/diş bakımı (3306)'],
  ['3307',   18, 18, 18, 'medium', 'tıraş/deodorant vb. (3307)'],
  ['3923',   18, 18, 18, 'medium', 'plastik ambalaj eşyası'],
  ['3924',   18, 18, 18, 'medium', 'plastik sofra/mutfak/ev eşyası'],
  ['3926',   18, 18, 18, 'medium', 'diğer plastik eşya'],
  ['5407',   26, 26, 26, 'medium', 'sentetik filament dokuma'],
  ['6911',   20, 20, 20, 'medium', 'porselen sofra/mutfak eşyası'],
  ['7005',   10, 10, 10, 'medium', 'float cam'],
  ['7010',   30, 30, 30, 'low',    'cam şişe/kavanoz (çoğunlukla 30)'],
  ['7013',   18, 18, 18, 'medium', 'sofra/mutfak camı'],
  ['7318',   16, 16, 16, 'medium', 'vida/cıvata'],
  ['7323',   18, 18, 18, 'medium', 'çelik sofra/mutfak eşyası'],
  ['8703',   20, 20, 40, 'low',    'binek otomobil çoğunlukla 20, bazı kalemler 40'],
  ['8704',   20, 20, 20, 'low',    'ticari araç (çoğunlukla 20)'],
  ['8708',   18, 18, 18, 'low',    'taşıt yedek parçası (çoğunlukla 18)'],
];

const q = (s) => (s === null || s === undefined) ? 'null' : `'${String(s).replace(/'/g, "''")}'`;
const range = (r) => {
  const m = String(r ?? '').split(/[–-]/).map((x) => Number(x.trim()));
  return m.length === 2 && m.every(Number.isFinite) ? m : [null, null];
};

let out = `-- ÜRETİLMİŞ DOSYA — elle düzenlemeyin: node tool/gen-reference-seed.mjs
-- Kaynak: docs/research/duty_rates.json, docs/research/freight.json, venezuela-ithalat.md.
-- Oranlar TAHMİNİDİR; tercihli anlaşma ve muafiyet kararnameleri hesaba katılmaz.

-- ───────────────────────── Fasıl oranları ─────────────────────────
insert into public.duty_rates (hs_chapter, ad_valorem_pct, iva_pct, customs_fee_pct, range_low, range_high, confidence, source, note) values\n`;
out += duty.map((d) => {
  const [lo, hi] = range(d.range);
  const note = {
    es: `Tasa estimada: mediana del capítulo ${d.hs_chapter} (p10–p90 ${d.range} %). No es la tarifa oficial de su partida; confirme con su agente de aduanas. No incluye preferencias ni exoneraciones.`,
    tr: `Tahmini: ${d.hs_chapter}. fasıl ortancası (p10–p90 %${d.range}). ${d.note} Tercih ve muafiyetler dahil değil.`,
    en: `Estimate: chapter ${d.hs_chapter} median (p10–p90 ${d.range} %). Not the official rate for your heading; confirm with a customs broker. Preferences and exemptions not included.`,
  };
  return `  (${q(d.hs_chapter)}, ${d.ad_valorem_pct}, 16, 1, ${lo ?? 'null'}, ${hi ?? 'null'}, ${q(d.confidence)}, ${q(d.source)}, ${q(JSON.stringify(note))})`;
}).join(',\n');
out += `
on conflict (hs_chapter) do update set ad_valorem_pct = excluded.ad_valorem_pct, range_low = excluded.range_low,
  range_high = excluded.range_high, confidence = excluded.confidence, source = excluded.source, note = excluded.note, updated_at = now();

-- ───────────────────────── GTİP önek oranları (alt kalem) ─────────────────────────
insert into public.duty_rates_hs (hs_prefix, ad_valorem_pct, range_low, range_high, confidence, source, note) values\n`;
out += HS_PREFIXES.map(([p, pct, lo, hi, conf, tr]) => {
  const note = {
    es: `Tasa estimada para la partida ${p}. No incluye preferencias ni exoneraciones.`,
    tr: `${tr}. Tahmini; tercih ve muafiyetler dahil değil.`,
    en: `Estimated rate for heading ${p}. Preferences and exemptions not included.`,
  };
  return `  (${q(p)}, ${pct}, ${lo}, ${hi}, ${q(conf)}, ${q(SRC_TARIFF)}, ${q(JSON.stringify(note))})`;
}).join(',\n');
out += `
on conflict (hs_prefix) do update set ad_valorem_pct = excluded.ad_valorem_pct, range_low = excluded.range_low,
  range_high = excluded.range_high, confidence = excluded.confidence, source = excluded.source, note = excluded.note, updated_at = now();

-- ───────────────────────── Navlun (vekil aralık; usd = orta değer) ─────────────────────────
insert into public.freight_rates (origin_port, dest_port, container_type, usd, usd_low, usd_high, usable_cbm, transit_days, valid_from, as_of, confidence, source) values\n`;
out += freight.map((f) => {
  const mid = Math.round((f.usd_low + f.usd_high) / 2);
  const usable = f.container === '40HC' ? 68 : 28;
  const validFrom = /^\d{4}-\d{2}$/.test(f.as_of) ? `${f.as_of}-01` : f.as_of;
  return `  (${q(f.origin)}, ${q(f.dest)}, ${q(f.container)}, ${mid}, ${f.usd_low}, ${f.usd_high}, ${usable}, ${f.transit_days}, date ${q(validFrom)}, ${q(f.as_of)}, ${q(f.confidence)}, ${q(f.source)})`;
}).join(',\n');
out += `
on conflict (origin_port, dest_port, container_type, valid_from) do update set usd = excluded.usd, usd_low = excluded.usd_low,
  usd_high = excluded.usd_high, transit_days = excluded.transit_days, as_of = excluded.as_of,
  confidence = excluded.confidence, source = excluded.source;
`;

fs.writeFileSync(path.join(root, 'supabase/seed_rates.sql'), out);
console.log(`supabase/seed_rates.sql: ${duty.length} fasıl, ${HS_PREFIXES.length} önek, ${freight.length} navlun`);
