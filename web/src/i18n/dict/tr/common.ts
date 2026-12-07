import type es from "../es/common";
import { states } from "../states";

const common: typeof es = {
  meta: {
    title: "Türk tedarikçiler, Venezuela'ya indirilmiş maliyetiyle",
    description:
      "Türkiye → Venezuela B2B pazarı: FOB fiyatlar, La Guaira, Puerto Cabello ve Maracaibo'ya tahmini indirilmiş maliyet, alım talepleri ve sohbet içinde teklif.",
  },
  nav: {
    breadcrumb: "Sayfa yolu",
    skip: "İçeriğe geç",
    primary: "Ana gezinme",
    market: "Pazar",
    home: "Ana sayfa",
    rfqs: "Talepler",
    messages: "Mesajlar",
    orders: "Siparişler",
    account: "Hesap",
    signIn: "Giriş",
    register: "Hesap oluştur",
    unread: { one: "{n} okunmamış", other: "{n} okunmamış" },
  },
  search: {
    label: "Ürün ara",
    placeholder: "Ürün, malzeme veya tedarikçi",
    submit: "Ara",
  },
  port: {
    label: "Varış limanı",
    short: "Varış",
  },
  lang: {
    label: "Dil",
    names: { es: "Español", tr: "Türkçe", en: "English" },
  },
  fx: {
    line: "BCV {rate} Bs./USD",
    asOf: "{date} itibarıyla",
  },
  units: {
    pcs: { short: "adet", one: "adet", other: "adet" },
    kg: { short: "kg", one: "kg", other: "kg" },
    m2: { short: "m²", one: "m²", other: "m²" },
    m: { short: "m", one: "m", other: "m" },
    set: { short: "takım", one: "takım", other: "takım" },
    box: { short: "koli", one: "koli", other: "koli" },
    ton: { short: "t", one: "ton", other: "ton" },
  },
  common: {
    days: { one: "{n} gün", other: "{n} gün" },
    seeAll: "Tümü",
    loading: "Yükleniyor…",
    retry: "Tekrar dene",
    back: "Geri",
    cancel: "Vazgeç",
    close: "Kapat",
    none: "—",
    optional: "isteğe bağlı",
    estimated: "Tahmini",
    perUnit: "{unit} başına",
  },
  price: {
    fob: "FOB",
    moq: "en az {qty}",
    fobAt: "FOB {port}",
    landed: "{port} indirilmiş",
    landedLabel: "{port} limanına tahmini indirilmiş maliyet, asgari sipariş için",
    from: "{qty} üzeri",
  },
  route: {
    aria: "{from} çıkışlı, {to} varışlı, {days} transit",
  },
  states: states.tr,
  form: {
    required: "Zorunlu",
  },
};

export default common;
