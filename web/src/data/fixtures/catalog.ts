/**
 * Sabit veri — katalog ve referans tabloları. Yalnız sunucuda kullanılır.
 * Şirket adları kurgusaldır. Ürün slug'ları seed/ içerik ajanının slug'larıyla aynıdır
 * (görseller eşlensin diye).
 */
import type {
  Category,
  CompanySummary,
  PriceTier,
  Product,
  ProductImage,
  Port,
  Session,
  SupplierDirectoryRow,
} from "../types";
import { FIXTURE_IMAGES } from "./images";

export const id = (prefix: string, n: number) =>
  `${prefix.padEnd(8, "0").slice(0, 8)}-0000-4000-8000-${String(n).padStart(12, "0")}`;

// ───────────── Limanlar, navlun, vergi, kur ─────────────

export const ports: Port[] = [
  { code: "TRMER", name: "Mersin", country: "TR", role: "origin", sort: 1 },
  { code: "TRIST", name: "İstanbul", country: "TR", role: "origin", sort: 2 },
  { code: "VELAG", name: "La Guaira", country: "VE", role: "destination", sort: 1 },
  { code: "VEPBL", name: "Puerto Cabello", country: "VE", role: "destination", sort: 2 },
  { code: "VEMAR", name: "Maracaibo", country: "VE", role: "destination", sort: 3 },
];

/** freight_rates — 40HC, usable_cbm 68. */
export const freightRates: { origin: string; dest: string; usd: number; usable_cbm: number; transit_days: number }[] = [
  { origin: "TRMER", dest: "VELAG", usd: 4850, usable_cbm: 68, transit_days: 24 },
  { origin: "TRMER", dest: "VEPBL", usd: 4700, usable_cbm: 68, transit_days: 26 },
  { origin: "TRMER", dest: "VEMAR", usd: 5350, usable_cbm: 68, transit_days: 31 },
  { origin: "TRIST", dest: "VELAG", usd: 5150, usable_cbm: 68, transit_days: 27 },
  { origin: "TRIST", dest: "VEPBL", usd: 4990, usable_cbm: 68, transit_days: 29 },
  { origin: "TRIST", dest: "VEMAR", usd: 5600, usable_cbm: 68, transit_days: 33 },
];

/** duty_rates — GTİP faslına göre tahmini ad valorem; IVA 16, hizmet bedeli 1. */
export const dutyRates: Record<string, { ad_valorem_pct: number; iva_pct: number; customs_fee_pct: number }> = {
  "11": { ad_valorem_pct: 10, iva_pct: 16, customs_fee_pct: 1 },
  "15": { ad_valorem_pct: 10, iva_pct: 16, customs_fee_pct: 1 },
  "19": { ad_valorem_pct: 15, iva_pct: 16, customs_fee_pct: 1 },
  "20": { ad_valorem_pct: 15, iva_pct: 16, customs_fee_pct: 1 },
  "34": { ad_valorem_pct: 15, iva_pct: 16, customs_fee_pct: 1 },
  "39": { ad_valorem_pct: 15, iva_pct: 16, customs_fee_pct: 1 },
  "63": { ad_valorem_pct: 20, iva_pct: 16, customs_fee_pct: 1 },
  "69": { ad_valorem_pct: 20, iva_pct: 16, customs_fee_pct: 1 },
  "84": { ad_valorem_pct: 10, iva_pct: 16, customs_fee_pct: 1 },
  "85": { ad_valorem_pct: 15, iva_pct: 16, customs_fee_pct: 1 },
  "87": { ad_valorem_pct: 15, iva_pct: 16, customs_fee_pct: 1 },
  "96": { ad_valorem_pct: 20, iva_pct: 16, customs_fee_pct: 1 },
};

/** fx_rates son satır (sabit veri; gerçek BCV kuru değildir). */
export const fx = { rate: 389.42, source: "BCV" };

// ───────────── Kategoriler ─────────────

const cat = (n: number, slug: string, hs: string, es: string, tr: string, en: string): Category => ({
  id: id("ca7e9000", n),
  parent_id: null,
  slug,
  name: { es, tr, en },
  hs_chapter: hs,
  image_path: null,
  sort: n,
});

export const categories: Category[] = [
  cat(1, "alimentos", "19", "Alimentos", "Gıda", "Food"),
  cat(2, "hogar-cocina", "73", "Hogar y cocina", "Ev ve mutfak", "Home & kitchen"),
  cat(3, "textil-hogar", "63", "Textil para el hogar", "Ev tekstili", "Home textiles"),
  cat(4, "construccion", "69", "Construcción", "Yapı malzemesi", "Building materials"),
  cat(5, "limpieza", "34", "Limpieza", "Temizlik", "Cleaning"),
  cat(6, "plasticos", "39", "Plásticos", "Plastik ürünler", "Plastics"),
  cat(7, "electrodomesticos", "85", "Electrodomésticos", "Küçük ev aletleri", "Small appliances"),
  cat(8, "autopartes", "87", "Autopartes", "Oto yedek parça", "Auto parts"),
];
const C = Object.fromEntries(categories.map((c) => [c.slug, c.id])) as Record<string, string>;

// ───────────── Tedarikçiler (TR) ─────────────

type S = Omit<
  SupplierDirectoryRow,
  "id" | "logo_path" | "cover_path" | "website" | "created_at" | "product_count" | "category_slugs" | "min_lead_time_days"
> & { n: number };
const sup = (s: S): SupplierDirectoryRow => {
  const { n, ...rest } = s;
  return {
    id: id("5e1a0000", n),
    logo_path: null,
    cover_path: null,
    website: null,
    created_at: "2026-01-15T10:00:00Z",
    product_count: 0,
    category_slugs: [],
    min_lead_time_days: null,
    ...rest,
  };
};

export const suppliers: SupplierDirectoryRow[] = [
  sup({
    n: 1,
    name: "Anadolu Mutfak Gereçleri San. A.Ş.",
    slug: "anadolu-mutfak",
    region: "Kayseri",
    city: "Kayseri",
    about: {
      es: "Fabricante de artículos de cocina en acero inoxidable y vajilla. Exporta a 23 países; línea propia de embalaje para contenedor.",
      tr: "Paslanmaz çelik mutfak gereçleri ve sofra takımı üreticisi. 23 ülkeye ihracat; konteynere uygun kendi ambalaj hattı.",
      en: "Manufacturer of stainless steel kitchenware and tableware. Exports to 23 countries; in-house container-ready packing line.",
    },
    founded_year: 1998,
    employees_range: "201-500",
    export_since: 2006,
    certifications: ["ISO 9001", "LFGB"],
    main_port: "TRMER",
    verification: "verified",
    verified_at: "2026-06-14T10:00:00Z",
    avg_response_minutes: 95,
    rating_avg: 4.7,
    rating_count: 18,
  }),
  sup({
    n: 2,
    name: "Denizli Havlu Tekstil Ltd. Şti.",
    slug: "denizli-havlu",
    region: "Denizli",
    city: "Denizli",
    about: {
      es: "Tejeduría y confección de toallas y lencería de cama en algodón turco. Teñido propio, colores bajo pedido desde 1.000 piezas.",
      tr: "Türk pamuğundan havlu ve nevresim dokuma ve konfeksiyon. Kendi boyahanesi; 1.000 adetten itibaren siparişe özel renk.",
      en: "Weaving and finishing of Turkish-cotton towels and bed linen. In-house dyeing; custom colours from 1,000 pieces.",
    },
    founded_year: 2004,
    employees_range: "51-200",
    export_since: 2009,
    certifications: ["OEKO-TEX 100", "ISO 9001"],
    main_port: "TRIST",
    verification: "verified",
    verified_at: "2026-05-02T10:00:00Z",
    avg_response_minutes: 40,
    rating_avg: 4.9,
    rating_count: 31,
  }),
  sup({
    n: 3,
    name: "Toros Gıda San. ve Tic. A.Ş.",
    slug: "toros-gida",
    region: "Mersin",
    city: "Tarsus",
    about: {
      es: "Pasta seca, harina y conservas. Planta a 40 km del puerto de Mersin; etiqueta en español y registro sanitario a cargo del importador.",
      tr: "Makarna, un ve konserve. Mersin limanına 40 km mesafede tesis; İspanyolca etiket, sağlık kaydı ithalatçıya ait.",
      en: "Dry pasta, flour and canned goods. Plant 40 km from Mersin port; Spanish labelling, health registration by importer.",
    },
    founded_year: 1987,
    employees_range: "201-500",
    export_since: 2001,
    certifications: ["ISO 22000", "HALAL"],
    main_port: "TRMER",
    verification: "verified",
    verified_at: "2026-03-20T10:00:00Z",
    avg_response_minutes: 180,
    rating_avg: 4.5,
    rating_count: 12,
  }),
  sup({
    n: 4,
    name: "Marmara Ambalaj Plastik A.Ş.",
    slug: "marmara-ambalaj",
    region: "Kocaeli",
    city: "Gebze",
    about: {
      es: "Inyección de plásticos para el hogar y envases. Moldes propios; personalización de color desde 3.000 juegos.",
      tr: "Ev tipi plastik ürünler ve ambalaj enjeksiyonu. Kendi kalıphanesi; 3.000 setten itibaren renk özelleştirme.",
      en: "Injection-moulded housewares and packaging. Own tool shop; colour customisation from 3,000 sets.",
    },
    founded_year: 2008,
    employees_range: "51-200",
    export_since: 2013,
    certifications: ["ISO 9001"],
    main_port: "TRIST",
    verification: "verified",
    verified_at: "2026-08-11T10:00:00Z",
    avg_response_minutes: 60,
    rating_avg: 4.6,
    rating_count: 9,
  }),
  sup({
    n: 5,
    name: "Ege Karo Yapı Malzemeleri San. A.Ş.",
    slug: "ege-karo",
    region: "Uşak",
    city: "Uşak",
    about: {
      es: "Porcelanato, revestimiento y grifería para obra. Despacho desde depósito en Mersin.",
      tr: "Porselen karo, duvar seramiği ve armatür. Mersin deposundan sevkiyat.",
      en: "Porcelain tiles, wall tiles and taps for construction. Shipped from a Mersin warehouse.",
    },
    founded_year: 2011,
    employees_range: "51-200",
    export_since: 2016,
    certifications: ["CE", "ISO 13006"],
    main_port: "TRMER",
    verification: "pending",
    verified_at: null,
    avg_response_minutes: 300,
    rating_avg: null,
    rating_count: 0,
  }),
  sup({
    n: 6,
    name: "Konya Kimya Temizlik Ürünleri Ltd. Şti.",
    slug: "konya-kimya",
    region: "Konya",
    city: "Konya",
    about: {
      es: "Detergentes en polvo y líquidos, marca propia o marca blanca. Fórmulas adaptadas a agua dura.",
      tr: "Toz ve sıvı deterjan; kendi markası veya özel marka. Sert suya uygun formüller.",
      en: "Powder and liquid detergents, own brand or private label. Formulas adapted to hard water.",
    },
    founded_year: 2002,
    employees_range: "51-200",
    export_since: 2010,
    certifications: ["ISO 9001", "ISO 14001"],
    main_port: "TRMER",
    verification: "verified",
    verified_at: "2026-04-08T10:00:00Z",
    avg_response_minutes: 120,
    rating_avg: 4.4,
    rating_count: 7,
  }),
  sup({
    n: 7,
    name: "Bursa Elektrikli Ev Aletleri Ltd.",
    slug: "bursa-ev-aletleri",
    region: "Bursa",
    city: "Nilüfer",
    about: {
      es: "Ensambla hervidores, licuadoras y planchas. Enchufe tipo A/B y 120 V para el mercado venezolano.",
      tr: "Su ısıtıcısı, blender ve ütü montajı. Venezuela pazarı için A/B tipi fiş ve 120 V.",
      en: "Assembles kettles, blenders and irons. Type A/B plug and 120 V for the Venezuelan market.",
    },
    founded_year: 2015,
    employees_range: "11-50",
    export_since: 2019,
    certifications: ["CE"],
    main_port: "TRIST",
    verification: "none",
    verified_at: null,
    avg_response_minutes: null,
    rating_avg: null,
    rating_count: 0,
  }),
  sup({
    n: 8,
    name: "Ege Zeytin Tarım Ürünleri A.Ş.",
    slug: "ege-zeytin",
    region: "İzmir",
    city: "Torbalı",
    about: {
      es: "Aceite de oliva extra virgen y de orujo. Envasado en bidón de 5 L y botella de vidrio.",
      tr: "Natürel sızma ve pirina zeytinyağı. 5 L teneke ve cam şişe dolum.",
      en: "Extra virgin and pomace olive oil. Packed in 5 L tins and glass bottles.",
    },
    founded_year: 1994,
    employees_range: "11-50",
    export_since: 2005,
    certifications: ["ISO 22000", "BRC"],
    main_port: "TRIST",
    verification: "verified",
    verified_at: "2026-07-01T10:00:00Z",
    avg_response_minutes: 75,
    rating_avg: 4.8,
    rating_count: 14,
  }),
  sup({
    n: 9,
    name: "Konya Oto Yedek Parça San. A.Ş.",
    slug: "konya-oto",
    region: "Konya",
    city: "Selçuklu",
    about: {
      es: "Pastillas y bandas de freno para vehículos livianos y camionetas. Catálogo con equivalencias OEM.",
      tr: "Binek ve hafif ticari araçlar için fren balatası. OEM muadil kataloğu.",
      en: "Brake pads and shoes for cars and pickups. Catalogue with OEM cross-references.",
    },
    founded_year: 1991,
    employees_range: "201-500",
    export_since: 2003,
    certifications: ["ISO/TS 16949", "ECE R90"],
    main_port: "TRMER",
    verification: "verified",
    verified_at: "2026-02-17T10:00:00Z",
    avg_response_minutes: 210,
    rating_avg: 4.3,
    rating_count: 5,
  }),
];
const SUP = (n: number) => id("5e1a0000", n);

export const supplierSummary = (s: SupplierDirectoryRow): CompanySummary => ({
  id: s.id,
  kind: "supplier",
  name: s.name,
  slug: s.slug,
  country: "TR",
  region: s.region,
  city: s.city,
  verification: s.verification,
  avg_response_minutes: s.avg_response_minutes,
});

// ───────────── Ürünler ─────────────

type P = {
  n: number;
  slug: string;
  supplier: number;
  category: string;
  hs: string;
  unit: Product["unit"];
  fob: "TRMER" | "TRIST";
  lead: number;
  upc: number;
  cbm: number;
  kg: number;
  sample: boolean;
  tiers: [number, number][];
  title: [string, string, string];
  desc: [string, string, string];
  specs: [string, string, string, string][];
  createdDaysAgo: number;
};

const defs: P[] = [
  {
    n: 1, slug: "toalla-algodon-70x140", supplier: 2, category: "textil-hogar", hs: "630260", unit: "pcs", fob: "TRIST",
    lead: 25, upc: 40, cbm: 0.11, kg: 20.5, sample: true, tiers: [[1000, 3.85], [3000, 3.55], [10000, 3.2]],
    title: ["Toalla de baño 70×140 cm, algodón 500 g/m²", "Banyo havlusu 70×140 cm, pamuk 500 g/m²", "Bath towel 70×140 cm, cotton 500 g/m²"],
    desc: [
      "Rizo doble de algodón peinado, orillo tejido. 12 colores en stock; color a pedido desde 3.000 piezas. Empaque de 40 piezas por caja, etiqueta en español.",
      "Çift havlı penye pamuk, dokuma kenar. Stokta 12 renk; 3.000 adetten itibaren siparişe özel renk. Kolide 40 adet, İspanyolca etiket.",
      "Double-loop combed cotton terry, woven border. 12 colours in stock; custom colour from 3,000 pcs. 40 pcs per carton, Spanish label.",
    ],
    specs: [["Material", "Malzeme", "Material", "100 % algodón"], ["Gramaje", "Gramaj", "Weight", "500 g/m²"], ["Medida", "Ölçü", "Size", "70 × 140 cm"], ["Colores", "Renkler", "Colours", "12"]],
    createdDaysAgo: 3,
  },
  {
    n: 2, slug: "juego-sabanas-queen", supplier: 2, category: "textil-hogar", hs: "630231", unit: "set", fob: "TRIST",
    lead: 30, upc: 20, cbm: 0.085, kg: 16, sample: true, tiers: [[500, 11.2], [1500, 10.4], [5000, 9.8]],
    title: ["Juego de sábanas queen, percal 200 hilos", "Kraliçe boy çarşaf takımı, 200 tel perkal", "Queen sheet set, 200-thread percale"],
    desc: [
      "Sábana ajustable 160×200, sábana plana y dos fundas. Percal 100 % algodón. 8 colores lisos.",
      "160×200 lastikli çarşaf, düz çarşaf ve iki yastık kılıfı. %100 pamuk perkal. 8 düz renk.",
      "Fitted sheet 160×200, flat sheet and two pillowcases. 100% cotton percale. 8 solid colours.",
    ],
    specs: [["Material", "Malzeme", "Material", "100 % algodón"], ["Hilos", "Tel sayısı", "Thread count", "200"], ["Piezas", "Parça", "Pieces", "4"]],
    createdDaysAgo: 12,
  },
  {
    n: 3, slug: "espagueti-500g", supplier: 3, category: "alimentos", hs: "190219", unit: "box", fob: "TRMER",
    lead: 15, upc: 1, cbm: 0.032, kg: 10.4, sample: true, tiers: [[1000, 7.1], [3000, 6.7], [6000, 6.35]],
    title: ["Espagueti 500 g, caja de 20 paquetes", "Spagetti 500 g, 20 paketlik koli", "Spaghetti 500 g, case of 20 packs"],
    desc: [
      "Sémola de trigo durum, secado a alta temperatura. Etiqueta en español; marca blanca desde 3.000 cajas. Vida útil 24 meses.",
      "Durum buğdayı irmiği, yüksek ısıda kurutma. İspanyolca etiket; 3.000 koliden itibaren özel marka. Raf ömrü 24 ay.",
      "Durum wheat semolina, high-temperature dried. Spanish label; private label from 3,000 cases. Shelf life 24 months.",
    ],
    specs: [["Peso neto", "Net ağırlık", "Net weight", "20 × 500 g"], ["Vida útil", "Raf ömrü", "Shelf life", "24 meses"], ["Proteína", "Protein", "Protein", "12,5 %"]],
    createdDaysAgo: 1,
  },
  {
    n: 4, slug: "pasta-de-pimiento-4500g", supplier: 3, category: "alimentos", hs: "200599", unit: "pcs", fob: "TRMER",
    lead: 20, upc: 4, cbm: 0.03, kg: 19, sample: false, tiers: [[800, 6.4], [2400, 5.95]],
    title: ["Pasta de pimiento rojo, lata 4,5 kg", "Biber salçası, 4,5 kg teneke", "Red pepper paste, 4.5 kg tin"],
    desc: [
      "Pasta de pimiento dulce para restaurantes y panaderías. Lata litografiada, 4 latas por caja.",
      "Restoran ve fırınlar için tatlı biber salçası. Baskılı teneke, kolide 4 adet.",
      "Sweet pepper paste for restaurants and bakeries. Printed tin, 4 tins per case.",
    ],
    specs: [["Brix", "Briks", "Brix", "28–30"], ["Envase", "Ambalaj", "Pack", "Lata 4,5 kg"]],
    createdDaysAgo: 20,
  },
  {
    n: 5, slug: "harina-de-trigo-50kg", supplier: 3, category: "alimentos", hs: "110100", unit: "pcs", fob: "TRMER",
    lead: 10, upc: 1, cbm: 0.075, kg: 50, sample: false, tiers: [[400, 19.8], [1200, 18.9]],
    title: ["Harina de trigo panadera, saco 50 kg", "Ekmeklik buğday unu, 50 kg çuval", "Bread wheat flour, 50 kg bag"],
    desc: [
      "Harina tipo 550 para pan de molde y canilla. Saco de polipropileno con liner. Máx. 540 sacos por 40HC por peso.",
      "Tost ve baton ekmek için tip 550 un. İç torbalı PP çuval. Ağırlık sınırı nedeniyle 40HC'de en fazla 540 çuval.",
      "Type 550 flour for sandwich and baguette bread. PP bag with liner. Max 540 bags per 40HC by weight.",
    ],
    specs: [["Proteína", "Protein", "Protein", "11,5 %"], ["Humedad", "Nem", "Moisture", "≤ 14,5 %"]],
    createdDaysAgo: 6,
  },
  {
    n: 6, slug: "aceite-de-oliva-5l", supplier: 8, category: "alimentos", hs: "150920", unit: "pcs", fob: "TRIST",
    lead: 14, upc: 4, cbm: 0.03, kg: 19.2, sample: true, tiers: [[600, 31.5], [1800, 29.9]],
    title: ["Aceite de oliva extra virgen, bidón 5 L", "Natürel sızma zeytinyağı, 5 L teneke", "Extra virgin olive oil, 5 L tin"],
    desc: [
      "Acidez ≤ 0,8 %. Cosecha 2026, prensado en frío. Etiqueta bilingüe español/inglés.",
      "Asitlik ≤ %0,8. 2026 hasadı, soğuk sıkım. İspanyolca/İngilizce etiket.",
      "Acidity ≤ 0.8%. 2026 harvest, cold pressed. Spanish/English label.",
    ],
    specs: [["Acidez", "Asitlik", "Acidity", "≤ 0,8 %"], ["Cosecha", "Hasat", "Harvest", "2026"]],
    createdDaysAgo: 9,
  },
  {
    n: 7, slug: "termo-acero-1l", supplier: 1, category: "hogar-cocina", hs: "961700", unit: "pcs", fob: "TRMER",
    lead: 30, upc: 24, cbm: 0.072, kg: 12, sample: true, tiers: [[500, 5.4], [1500, 4.95], [5000, 4.6]],
    title: ["Termo de acero inoxidable 1 L, doble pared", "Paslanmaz çelik termos 1 L, çift cidarlı", "Stainless steel vacuum flask 1 L"],
    desc: [
      "Acero 18/8, mantiene caliente 12 h y frío 24 h. Tapa con vaso. Caja individual con texto en español.",
      "18/8 çelik, 12 saat sıcak 24 saat soğuk tutar. Bardaklı kapak. İspanyolca yazılı tekli kutu.",
      "18/8 steel, keeps hot 12 h and cold 24 h. Cup lid. Individual box with Spanish text.",
    ],
    specs: [["Capacidad", "Hacim", "Capacity", "1.000 ml"], ["Acero", "Çelik", "Steel", "18/8 (304)"], ["Calor", "Sıcak", "Hot", "12 h"]],
    createdDaysAgo: 2,
  },
  {
    n: 8, slug: "vajilla-porcelana-24p", supplier: 1, category: "hogar-cocina", hs: "691110", unit: "set", fob: "TRMER",
    lead: 35, upc: 2, cbm: 0.09, kg: 16, sample: true, tiers: [[300, 22.8], [900, 21.1]],
    title: ["Vajilla de porcelana 24 piezas, blanca", "Porselen yemek takımı 24 parça, beyaz", "Porcelain dinnerware 24 pieces, white"],
    desc: [
      "Servicio para 6: platos llanos, hondos, de postre y tazas. Apta para lavavajillas y microondas.",
      "6 kişilik: düz, çukur, tatlı tabağı ve fincan. Bulaşık makinesi ve mikrodalgaya uygun.",
      "Service for 6: dinner, soup and dessert plates plus cups. Dishwasher and microwave safe.",
    ],
    specs: [["Piezas", "Parça", "Pieces", "24"], ["Material", "Malzeme", "Material", "Porcelana"]],
    createdDaysAgo: 15,
  },
  {
    n: 9, slug: "recipientes-plasticos-set", supplier: 4, category: "plasticos", hs: "392410", unit: "set", fob: "TRIST",
    lead: 20, upc: 12, cbm: 0.11, kg: 6, sample: true, tiers: [[1000, 3.15], [3000, 2.85], [10000, 2.6]],
    title: ["Juego de 5 recipientes plásticos con tapa", "Kapaklı 5'li plastik saklama kabı seti", "Set of 5 plastic food containers with lids"],
    desc: [
      "Polipropileno libre de BPA, de 0,3 a 2,5 L. Apilables, aptos para microondas sin tapa.",
      "BPA içermeyen polipropilen, 0,3–2,5 L. İç içe geçer, kapaksız mikrodalgaya uygun.",
      "BPA-free polypropylene, 0.3 to 2.5 L. Nesting; microwave safe without lid.",
    ],
    specs: [["Material", "Malzeme", "Material", "PP sin BPA"], ["Capacidades", "Hacimler", "Sizes", "0,3–2,5 L"]],
    createdDaysAgo: 4,
  },
  {
    n: 10, slug: "porcelanato-60x60", supplier: 5, category: "construccion", hs: "690721", unit: "m2", fob: "TRMER",
    lead: 21, upc: 1.44, cbm: 0.019, kg: 32, sample: true, tiers: [[1440, 7.4], [4320, 6.85]],
    title: ["Porcelanato esmaltado 60×60 cm, mate", "Sırlı porselen karo 60×60 cm, mat", "Glazed porcelain tile 60×60 cm, matt"],
    desc: [
      "Rectificado, PEI 4, absorción < 0,5 %. Caja de 4 piezas (1,44 m²). Por peso, un 40HC lleva unos 1.500 m².",
      "Rektifiyeli, PEI 4, su emme < %0,5. Kutuda 4 adet (1,44 m²). Ağırlık nedeniyle 40HC yaklaşık 1.500 m² alır.",
      "Rectified, PEI 4, absorption < 0.5%. Box of 4 (1.44 m²). By weight a 40HC takes about 1,500 m².",
    ],
    specs: [["Formato", "Ebat", "Size", "60 × 60 cm"], ["PEI", "PEI", "PEI", "4"], ["Espesor", "Kalınlık", "Thickness", "9 mm"]],
    createdDaysAgo: 8,
  },
  {
    n: 11, slug: "grifo-lavamanos-monomando", supplier: 5, category: "construccion", hs: "848180", unit: "pcs", fob: "TRMER",
    lead: 25, upc: 10, cbm: 0.045, kg: 14, sample: true, tiers: [[300, 14.9], [1000, 13.6]],
    title: ["Grifo monomando para lavamanos, cromado", "Tek kollu lavabo bataryası, krom", "Single-lever basin mixer, chrome"],
    desc: [
      "Cuerpo de latón, cartucho cerámico 35 mm. Incluye mangueras de 40 cm.",
      "Pirinç gövde, 35 mm seramik kartuş. 40 cm hortumlar dahil.",
      "Brass body, 35 mm ceramic cartridge. 40 cm hoses included.",
    ],
    specs: [["Cuerpo", "Gövde", "Body", "Latón"], ["Cartucho", "Kartuş", "Cartridge", "35 mm"]],
    createdDaysAgo: 30,
  },
  {
    n: 12, slug: "detergente-polvo-3kg", supplier: 6, category: "limpieza", hs: "340220", unit: "pcs", fob: "TRMER",
    lead: 12, upc: 6, cbm: 0.052, kg: 18.6, sample: true, tiers: [[2000, 2.45], [6000, 2.29]],
    title: ["Detergente en polvo 3 kg, uso manual y lavadora", "Toz deterjan 3 kg, elde ve makinede", "Powder detergent 3 kg, hand and machine wash"],
    desc: [
      "Fórmula para agua dura, aroma floral. Bolsa con asa, 6 por caja; marca blanca desde 6.000 unidades.",
      "Sert suya uygun formül, çiçek kokulu. Saplı torba, kolide 6 adet; 6.000 adetten itibaren özel marka.",
      "Hard-water formula, floral scent. Bag with handle, 6 per case; private label from 6,000 units.",
    ],
    specs: [["Peso", "Ağırlık", "Weight", "3 kg"], ["Uso", "Kullanım", "Use", "Manual / lavadora"]],
    createdDaysAgo: 5,
  },
  {
    n: 13, slug: "hervidor-electrico-17l", supplier: 7, category: "electrodomesticos", hs: "851671", unit: "pcs", fob: "TRIST",
    lead: 28, upc: 6, cbm: 0.06, kg: 7.5, sample: true, tiers: [[600, 8.9], [2000, 8.1]],
    title: ["Hervidor eléctrico 1,7 L, 120 V", "Elektrikli su ısıtıcısı 1,7 L, 120 V", "Electric kettle 1.7 L, 120 V"],
    desc: [
      "Cuerpo de acero, base 360°, apagado automático. Enchufe tipo A, 120 V / 60 Hz.",
      "Çelik gövde, 360° taban, otomatik kapanma. A tipi fiş, 120 V / 60 Hz.",
      "Steel body, 360° base, auto shut-off. Type A plug, 120 V / 60 Hz.",
    ],
    specs: [["Potencia", "Güç", "Power", "1.500 W"], ["Tensión", "Gerilim", "Voltage", "120 V / 60 Hz"]],
    createdDaysAgo: 11,
  },
  {
    n: 14, slug: "pastillas-freno-delanteras", supplier: 9, category: "autopartes", hs: "870830", unit: "set", fob: "TRMER",
    lead: 18, upc: 20, cbm: 0.03, kg: 22, sample: true, tiers: [[500, 6.8], [2000, 6.1]],
    title: ["Pastillas de freno delanteras, juego", "Ön fren balatası, takım", "Front brake pads, set"],
    desc: [
      "Compuesto semimetálico, homologación ECE R90. Referencias para Toyota, Chevrolet y Ford comunes en Venezuela.",
      "Yarı metalik karışım, ECE R90 onaylı. Venezuela'da yaygın Toyota, Chevrolet ve Ford modelleri için.",
      "Semi-metallic compound, ECE R90 approved. Fitments for Toyota, Chevrolet and Ford common in Venezuela.",
    ],
    specs: [["Compuesto", "Karışım", "Compound", "Semimetálico"], ["Norma", "Standart", "Standard", "ECE R90"]],
    createdDaysAgo: 7,
  },
];

// supplier_directory türetilmiş alanları (ürün sayısı, kategoriler, en kısa termin)
for (const s of suppliers) {
  const n = Number(s.id.slice(-12));
  const mine = defs.filter((d) => d.supplier === n);
  s.product_count = mine.length;
  s.category_slugs = [...new Set(mine.map((d) => d.category))];
  s.min_lead_time_days = mine.length ? Math.min(...mine.map((d) => d.lead)) : null;
}

export interface FixtureProduct {
  product: Product;
  tiers: PriceTier[];
  images: ProductImage[];
}

export function buildProducts(now: Date): FixtureProduct[] {
  return defs.map((d) => {
    const pid = id("90d0c700", d.n);
    const created = new Date(now.getTime() - d.createdDaysAgo * 86_400_000).toISOString();
    const files = FIXTURE_IMAGES[d.slug] ?? [];
    return {
      product: {
        id: pid,
        company_id: SUP(d.supplier),
        category_id: C[d.category],
        slug: d.slug,
        title: { es: d.title[0], tr: d.title[1], en: d.title[2] },
        description: { es: d.desc[0], tr: d.desc[1], en: d.desc[2] },
        specs: d.specs.map(([es, tr, en, v]) => ({ k: { es, tr, en }, v })),
        hs_code: d.hs,
        unit: d.unit,
        moq: d.tiers[0][0],
        fob_port: d.fob,
        lead_time_days: d.lead,
        units_per_carton: d.upc,
        carton_cbm: d.cbm,
        carton_kg: d.kg,
        sample_available: d.sample,
        status: "active",
        created_at: created,
        updated_at: created,
      },
      tiers: d.tiers.map(([min_qty, unit_price_usd]) => ({ min_qty, unit_price_usd })),
      images: files.map((path, i) => ({ id: id("1a6e0000", d.n * 10 + i), product_id: pid, path, sort: i })),
    };
  });
}

// ───────────── Oturum (demo alıcı) ─────────────

export const buyerCompany: CompanySummary = {
  id: id("b0e70000", 1),
  kind: "buyer",
  name: "Distribuidora El Trigal, C.A.",
  slug: "distribuidora-el-trigal",
  country: "VE",
  region: "Carabobo",
  city: "Valencia",
  verification: "verified",
  avg_response_minutes: 35,
};

export const buyerSession: Session = {
  profile: {
    id: id("9f0f1100", 1),
    role: "buyer",
    full_name: "Mariela Contreras",
    locale: "es",
    data_saver: false,
  },
  company: buyerCompany,
};

export const SUPPLIER_PROFILE = (n: number) => id("9f0f1100", 100 + n);
