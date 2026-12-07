/**
 * Sabit veri — zamana bağlı kayıtlar (talepler, konuşmalar, teklifler, siparişler).
 * Tarihler ilk istekteki "şimdi"ye göre üretilir ki panolar her gün anlamlı kalsın.
 */
import type {
  RfqStatus,
  Conversation,
  Message,
  Order,
  OrderEvent,
  QuoteWithItems,
  RfqBoardRow,
} from "../types";
import { buyerCompany, buyerSession, categories, id, SUPPLIER_PROFILE, suppliers } from "./catalog";

/** Sabit veri deposundaki talep: görünüm satırı + tablodaki durum. */
export type StoredRfq = RfqBoardRow & { status: RfqStatus };

const DAY = 86_400_000;

export function buildActivity(now: Date) {
  const t = (days: number, hours = 0, minutes = 0) =>
    new Date(now.getTime() + days * DAY + hours * 3_600_000 + minutes * 60_000).toISOString();
  const d = (days: number) => t(days).slice(0, 10);
  const catId = (slug: string) => categories.find((c) => c.slug === slug)!.id;
  const supId = (n: number) => suppliers[n - 1].id;
  const pid = (n: number) => id("90d0c700", n);
  const me = buyerSession.profile.id;

  // ───────────── Talepler ─────────────
  const rfq = (
    n: number,
    cat: string,
    title: string,
    titleTr: string,
    details: string,
    detailsTr: string | null,
    qty: number,
    unit: RfqBoardRow["unit"],
    target: number | null,
    dest: string,
    neededIn: number | null,
    region: string,
    verified: boolean,
    quotes: number,
    createdHoursAgo: number,
  ): StoredRfq => ({
    id: id("12f90000", n),
    category_id: catId(cat),
    category_slug: cat,
    category_name: categories.find((c) => c.slug === cat)!.name,
    is_mine: false,
    quoted_by_me: false,
    title,
    details,
    lang: "es",
    translations: detailsTr ? { tr: { title: titleTr, details: detailsTr } } : {},
    qty,
    unit,
    target_price_usd: target,
    dest_port: dest,
    needed_by: neededIn === null ? null : d(neededIn),
    status: "open",
    quote_count: quotes,
    created_at: t(0, -createdHoursAgo),
    expires_at: t(30, -createdHoursAgo),
    buyer_region: region,
    buyer_verified: verified,
  });

  const rfqs: StoredRfq[] = [
    rfq(1, "textil-hogar", "Toallas de mano 50×90 cm, 450 g/m², colores surtidos", "El havlusu 50×90 cm, 450 g/m², karışık renk",
      "Para cadena de 6 tiendas. Empaque individual con etiqueta en español. Entrega CFR Puerto Cabello.",
      "6 mağazalık zincir için. İspanyolca etiketli tekli ambalaj. Teslim CFR Puerto Cabello.",
      5000, "pcs", 1.6, "VEPBL", 60, "Carabobo", true, 3, 2),
    rfq(2, "alimentos", "Espagueti 1 kg marca blanca, 20 toneladas", "Özel marka spagetti 1 kg, 20 ton",
      "Pasta larga, sémola de durum. Necesitamos diseño de empaque con nuestra marca y registro sanitario vigente del fabricante.",
      "Uzun makarna, durum irmiği. Kendi markamızla ambalaj tasarımı ve üreticinin geçerli sağlık belgesi gerekli.",
      20, "ton", 720, "VELAG", 45, "Miranda", true, 5, 5),
    rfq(3, "construccion", "Cerámica para piso 45×45, tráfico alto", "Yer seramiği 45×45, yoğun trafik",
      "Color beige o gris claro, PEI 4 o superior. Para obra comercial en Maracaibo.", null,
      3000, "m2", 5.2, "VEMAR", 75, "Zulia", false, 1, 26),
    rfq(4, "plasticos", "Envases PET 500 ml con tapa, aptos para agua", "Kapaklı 500 ml PET şişe, su için uygun",
      "Cuello 28 mm, transparente. Entrega en dos despachos.", "28 mm ağız, şeffaf. İki sevkiyatta teslim.",
      200000, "pcs", 0.045, "VEPBL", 50, "Lara", true, 0, 30),
    rfq(5, "hogar-cocina", "Ollas industriales de aluminio 50 L para restaurantes", "Restoranlar için 50 L endüstriyel alüminyum tencere",
      "Con tapa y asas remachadas. Indicar espesor de pared.", "Kapaklı, perçinli kulplu. Cidar kalınlığını belirtiniz.",
      120, "pcs", 85, "VELAG", 40, "Distrito Capital", true, 2, 50),
    rfq(6, "limpieza", "Detergente líquido 5 L, aroma limón", "Sıvı deterjan 5 L, limon kokulu",
      "Bidón con asa, etiqueta en español. Muestra antes de confirmar.", null,
      3000, "pcs", 3.1, "VEPBL", null, "Carabobo", false, 4, 75),
    rfq(7, "electrodomesticos", "Licuadoras 1,5 L, 120 V, vaso de vidrio", "Blender 1,5 L, 120 V, cam hazne",
      "Potencia mínima 600 W. Garantía de repuestos 1 año.", "En az 600 W. 1 yıl yedek parça garantisi.",
      400, "pcs", 16, "VELAG", 60, "Anzoátegui", true, 1, 98),
    rfq(8, "autopartes", "Pastillas de freno para Toyota Hilux 2016–2022", "Toyota Hilux 2016–2022 için fren balatası",
      "Delanteras y traseras. Indicar referencia OEM equivalente.", "Ön ve arka. OEM muadil referansı belirtiniz.",
      800, "set", 9, "VELAG", 45, "Nueva Esparta", true, 2, 140),
  ];

  // ───────────── Konuşmalar, mesajlar, teklifler ─────────────
  const conv = (n: number, supplier: number, createdDaysAgo: number, unread: number): Conversation => ({
    id: id("c0417000", n),
    buyer_company_id: buyerCompany.id,
    supplier_company_id: supId(supplier),
    last_message_at: null,
    last_message_preview: null,
    last_message_kind: null,
    buyer_last_read_at: null,
    supplier_last_read_at: null,
    buyer_unread: unread,
    supplier_unread: 0,
    last_message_translations: {},
    created_at: t(-createdDaysAgo),
  });

  const conversations: Conversation[] = [conv(1, 2, 3, 2), conv(2, 1, 14, 0), conv(3, 3, 5, 1), conv(4, 4, 1, 0), conv(5, 6, 40, 0)];

  let mn = 0;
  const msg = (
    c: number,
    from: "buyer" | "supplier" | "system",
    supplier: number,
    at: string,
    body: string,
    lang: Message["lang"],
    translations: Message["translations"] = {},
    extra: Partial<Message> = {},
  ): Message => {
    mn += 1;
    return {
      id: id("3e55a000", mn),
      conversation_id: id("c0417000", c),
      sender_id: from === "buyer" ? me : from === "supplier" ? SUPPLIER_PROFILE(supplier) : null,
      kind: from === "system" ? "system" : "text",
      body,
      lang: from === "system" ? null : lang,
      translations,
      attachment_path: null,
      attachment_meta: null,
      product_id: null,
      rfq_id: null,
      quote_id: null,
      system_event: null,
      client_id: id("c11e0000", mn),
      created_at: at,
      ...extra,
    };
  };

  const quotes: QuoteWithItems[] = [
    {
      id: id("90a7e000", 1),
      conversation_id: id("c0417000", 1),
      supplier_company_id: supId(2),
      buyer_company_id: buyerCompany.id,
      rfq_id: null,
      status: "sent",
      incoterm: "FOB",
      origin_port: "TRIST",
      dest_port: "VEPBL",
      lead_time_days: 25,
      valid_until: d(10),
      payment_terms: "30 % anticipo, 70 % contra copia de BL",
      notes: "Colores según carta enviada. Etiqueta en español incluida.",
      freight_usd: 0,
      total_usd: 3000 * 3.55 + 2000 * 1.72,
      total_cbm: 11,
      created_at: t(-1, -4, -12),
      responded_at: null,
      order_number: null,
      items: [
        { id: id("91a7e000", 1), quote_id: id("90a7e000", 1), product_id: pid(1), description: "Toalla de baño 70×140 cm, 500 g/m²", qty: 3000, unit: "pcs", unit_price_usd: 3.55, cbm: 8.25, sort: 0 },
        { id: id("91a7e000", 2), quote_id: id("90a7e000", 1), product_id: null, description: "Toalla de mano 50×90 cm, 450 g/m²", qty: 2000, unit: "pcs", unit_price_usd: 1.72, cbm: 2.75, sort: 1 },
      ],
    },
    {
      id: id("90a7e000", 2),
      conversation_id: id("c0417000", 2),
      supplier_company_id: supId(1),
      buyer_company_id: buyerCompany.id,
      rfq_id: null,
      status: "accepted",
      incoterm: "FOB",
      origin_port: "TRMER",
      dest_port: "VELAG",
      lead_time_days: 30,
      valid_until: d(-5),
      payment_terms: "30 % anticipo, 70 % contra copia de BL",
      notes: "",
      freight_usd: 0,
      total_usd: 1500 * 4.95 + 300 * 22.8,
      total_cbm: 18,
      created_at: t(-13, -2),
      responded_at: t(-12, -1),
      order_number: "TRT-26-000041",
      items: [
        { id: id("91a7e000", 3), quote_id: id("90a7e000", 2), product_id: pid(7), description: "Termo de acero inoxidable 1 L", qty: 1500, unit: "pcs", unit_price_usd: 4.95, cbm: 4.5, sort: 0 },
        { id: id("91a7e000", 4), quote_id: id("90a7e000", 2), product_id: pid(8), description: "Vajilla de porcelana 24 piezas", qty: 300, unit: "set", unit_price_usd: 22.8, cbm: 13.5, sort: 1 },
      ],
    },
    {
      id: id("90a7e000", 3),
      conversation_id: id("c0417000", 3),
      supplier_company_id: supId(3),
      buyer_company_id: buyerCompany.id,
      rfq_id: rfqs[1].id,
      status: "sent",
      incoterm: "CFR",
      origin_port: "TRMER",
      dest_port: "VELAG",
      lead_time_days: 21,
      valid_until: d(6),
      payment_terms: "50 % anticipo, 50 % contra BL",
      notes: "Diseño de empaque incluido. Registro sanitario a cargo del importador.",
      freight_usd: 4850,
      total_usd: 2000 * 7.25 + 4850,
      total_cbm: 64,
      created_at: t(-1, -9),
      responded_at: null,
      order_number: null,
      items: [
        { id: id("91a7e000", 5), quote_id: id("90a7e000", 3), product_id: pid(3), description: "Espagueti 1 kg marca blanca, caja 10 × 1 kg", qty: 2000, unit: "box", unit_price_usd: 7.25, cbm: 64, sort: 0 },
      ],
    },
  ];

  const messages: Message[] = [
    // Konuşma 1 — Denizli Havlu (havlu, açık teklif)
    msg(1, "buyer", 2, t(-3, -2), "Buenos días. Nos interesa esta toalla para nuestras tiendas en Valencia y Maracay. ¿Tienen el modelo en 50×90?", "es",
      { tr: "Günaydın. Bu havluyla Valencia ve Maracay'daki mağazalarımız için ilgileniyoruz. 50×90 ölçüsü de var mı?" },
      { kind: "product", product_id: pid(1) }),
    msg(1, "supplier", 2, t(-3, -1, -15), "Merhaba, ilginiz için teşekkürler. 50×90 el havlusu da üretiyoruz; iki ölçüyü aynı sevkiyatta gönderebiliriz.", "tr",
      { es: "Hola, gracias por su interés. También fabricamos la toalla de mano 50×90; podemos enviar ambas medidas en el mismo embarque." }),
    msg(1, "buyer", 2, t(-2, -5), "Perfecto. ¿Qué precio nos da por 3.000 de baño y 2.000 de mano? Destino Puerto Cabello; ¿nos puede cotizar CFR?", "es",
      { tr: "Harika. 3.000 banyo ve 2.000 el havlusu için fiyatınız nedir? Varış Puerto Cabello; CFR fiyat verebilir misiniz?" }),
    msg(1, "supplier", 2, t(-1, -4, -12), "", "tr", {}, { kind: "quote", quote_id: quotes[0].id }),
    msg(1, "supplier", 2, t(-1, -4, -10), "Teklif 10 gün geçerli. Ödeme gelirse 18 Aralık yüklemesine yetiştirebiliriz.", "tr",
      { es: "La cotización es válida por 10 días. Si recibimos el pago, llegamos a la carga del 18 de diciembre." }),
    msg(1, "supplier", 2, t(0, -3, -40), "Numune gönderebiliriz, kargo ücreti alıcıya aittir.", "tr", {}),

    // Konuşma 2 — Anadolu Mutfak (kabul edilmiş teklif → sipariş)
    msg(2, "buyer", 1, t(-14), "Buenas tardes. Necesitamos termos de 1 L y vajillas de 24 piezas para la temporada de diciembre.", "es",
      { tr: "İyi günler. Aralık sezonu için 1 L termos ve 24 parçalık yemek takımına ihtiyacımız var." }, { kind: "product", product_id: pid(7) }),
    msg(2, "supplier", 1, t(-13, -2), "", "tr", {}, { kind: "quote", quote_id: quotes[1].id }),
    msg(2, "system", 1, t(-12, -1), "", null, {}, { system_event: "quote_accepted", quote_id: quotes[1].id }),
    msg(2, "system", 1, t(-8), "", null, {}, { system_event: "order_status:payment_confirmed" }),
    msg(2, "system", 1, t(-6, -3), "", null, {}, { system_event: "order_status:in_production" }),
    msg(2, "supplier", 1, t(-6, -2), "Üretim başladı. Yükleme için hazır olma tarihi 20 Aralık.", "tr",
      { es: "Comenzó la producción. Fecha de listo para carga: 20 de diciembre." }),

    // Konuşma 3 — Toros Gıda (talep yanıtı, CFR teklifi)
    msg(3, "supplier", 3, t(-1, -10), "Talebinizi gördük. Özel marka spagetti için 2.000 koli (20 ton) teklifimizi gönderiyoruz.", "tr",
      { es: "Vimos su solicitud. Le enviamos nuestra cotización por 2.000 cajas (20 toneladas) de espagueti con su marca." },
      { kind: "rfq", rfq_id: rfqs[1].id }),
    msg(3, "supplier", 3, t(-1, -9), "", "tr", {}, { kind: "quote", quote_id: quotes[2].id }),

    // Konuşma 4 — Marmara Ambalaj (yanıt bekliyor)
    msg(4, "buyer", 2, t(0, -20), "Hola. ¿Pueden hacer el juego de recipientes en color verde? Serían 3.000 juegos.", "es",
      { tr: "Merhaba. Saklama kabı setini yeşil renkte yapabilir misiniz? 3.000 set olacak." }, { kind: "product", product_id: pid(9) }),

    // Konuşma 5 — Konya Kimya (yolda olan sipariş)
    msg(5, "system", 6, t(-4), "", null, {}, { system_event: "order_status:shipped" }),
    msg(5, "supplier", 6, t(-4, 1), "Mal gemiye yüklendi. Konşimento ektedir.", "tr", { es: "La mercancía ya está embarcada. Adjuntamos el conocimiento de embarque." }),
  ];

  // ───────────── Siparişler ─────────────
  const orders: Order[] = [
    {
      id: id("0d0e7000", 1),
      number: "TRT-26-000041",
      quote_id: quotes[1].id,
      conversation_id: id("c0417000", 2),
      buyer_company_id: buyerCompany.id,
      supplier_company_id: supId(1),
      status: "in_production",
      total_usd: quotes[1].total_usd,
      paid_usd: Math.round(quotes[1].total_usd * 0.3 * 100) / 100,
      vessel: null,
      bl_number: null,
      created_at: t(-12, -1),
      updated_at: t(-6, -3),
    },
    {
      id: id("0d0e7000", 2),
      number: "TRT-26-000037",
      quote_id: id("90a7e000", 9),
      conversation_id: id("c0417000", 5),
      buyer_company_id: buyerCompany.id,
      supplier_company_id: supId(6),
      status: "shipped",
      total_usd: 20250,
      paid_usd: 20250,
      vessel: "MV Cordillera Sur",
      bl_number: "MERLAG2611-0457",
      created_at: t(-38),
      updated_at: t(-4),
    },
  ];
  const ev = (o: number, n: number, status: OrderEvent["status"], at: string, note = ""): OrderEvent => ({
    id: id("e7e70000", o * 20 + n),
    order_id: id("0d0e7000", o),
    status,
    note,
    attachment_path: null,
    actor_id: null,
    created_at: at,
  });
  const events: OrderEvent[] = [
    ev(1, 1, "confirmed", t(-12, -1)),
    ev(1, 2, "proforma_sent", t(-11)),
    ev(1, 3, "payment_reported", t(-9), "Zelle · 30 %"),
    ev(1, 4, "payment_confirmed", t(-8)),
    ev(1, 5, "in_production", t(-6, -3)),
    ev(2, 1, "confirmed", t(-38)),
    ev(2, 2, "proforma_sent", t(-37)),
    ev(2, 3, "payment_reported", t(-35), "USDT"),
    ev(2, 4, "payment_confirmed", t(-35)),
    ev(2, 5, "in_production", t(-30)),
    ev(2, 6, "ready_to_ship", t(-10)),
    ev(2, 7, "shipped", t(-4)),
  ];

  return { rfqs, conversations, messages, quotes, orders, events };
}

export type Activity = ReturnType<typeof buildActivity>;
