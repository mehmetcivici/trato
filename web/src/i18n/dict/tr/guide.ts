import type guideEs from "../es/guide";

/** Rehberler (/ayuda), alt bilgi, fotoğraf lisansları ve SEO metinleri. Marka adı {brand} ile doldurulur. */
const guide: typeof guideEs = {
  guide: {
    title: "Rehberler",
    intro: "Venezuela'ya indirilmiş maliyet nasıl hesaplanır, ödeme nasıl yapılır ve bir sipariş nasıl ilerler.",
    onThisPage: "Bu sayfada",
    allGuides: "Tüm rehberler",
    sections: { one: "{n} bölüm", other: "{n} bölüm" },
    questions: { one: "{n} soru", other: "{n} soru" },
    topics: {
      "como-funciona": "Nasıl çalışır",
      "costo-puesto": "İndirilmiş maliyet",
      incoterms: "Incoterms",
      pagos: "Ödemeler",
      verificacion: "Doğrulama",
      preguntas: "Sık sorulan sorular",
    },
    toolsTitle: "Gerçek veriyle",
    tryProduct: "Bir ürünün indirilmiş maliyetini hesaplayın",
    tryProductText: "Miktarı ve limanı değiştirin; dökümü, vergi aralığını ve güven düzeyini görün.",
    tryCredits: "Fotoğraflar ve lisanslar",
    tryCreditsText: "Katalogdaki her görselin yazarı, lisansı ve kaynağı.",
    open: "Aç",
    notFound: "Rehber bulunamadı",
    breadcrumb: "Rehberler",
  },
  footer: {
    label: "Site bilgileri",
    guides: "Rehberler",
    photos: "Fotoğraf lisansları",
    legal: "Ödeme platform dışında yapılır; {brand} para almaz. Gösterilen maliyetler tahmindir, teklif değildir.",
    language: "Dil",
    fx: "Kur",
  },
  credits: {
    title: "Fotoğraf lisansları",
    intro:
      "{brand} fotoğrafları Pixabay, Unsplash ve Wikimedia Commons kaynaklıdır; Pixabay İçerik Lisansı, Unsplash Lisansı ya da Creative Commons lisanslarıyla kullanılır. Her görsel aşağıda başlık, yazar, lisans ve kaynakla belirtilmiştir.",
    changes:
      "Görseller yeniden boyutlandırıldı ve JPEG'e çevrildi; başka bir değişiklik yapılmadı. CC BY-SA görsellerin kopyaları aslıyla aynı lisansla dağıtılır. Sitenin kodu bu lisanslara tabi değildir.",
    products: "Ürünler",
    categories: "Kategoriler",
    count: { one: "{n} fotoğraf", other: "{n} fotoğraf" },
    cols: { photo: "Fotoğraf", title: "Başlık", author: "Yazar", license: "Lisans", source: "Kaynak", usedIn: "Kullanıldığı yer" },
    viewSource: "Aslını gör",
    empty: "Henüz lisans bilgisi kayıtlı fotoğraf yok.",
    unknownAuthor: "Yazar belirtilmemiş",
  },
  seo: {
    home: {
      description:
        "FOB fiyatlar ve La Guaira, Puerto Cabello, Maracaibo'ya tahmini indirilmiş maliyet. Türk tedarikçiler, alım talepleri ve sohbet içinde teklif.",
    },
    rfqs: {
      title: "Açık teklif talepleri",
      description: "Venezuela'daki alıcıların açık talepleri. Türk tedarikçiler FOB fiyat, incoterm ve teslim süresiyle yanıt verir.",
    },
    guide: {
      title: "İthalat rehberleri Türkiye–Venezuela",
      description:
        "Venezuela'ya indirilmiş maliyet, incoterms, sevkiyat, ödemeler ve tedarikçi doğrulaması; rakamlarla ve hesaplı örneklerle.",
    },
    credits: {
      title: "Fotoğraf lisansları",
      description: "Katalogdaki her fotoğrafın yazarı, lisansı ve kaynağı: CC0, kamu malı, CC BY ve CC BY-SA.",
    },
    product: "{title}. FOB {price} / {unit}, asgari sipariş {moq}, üretim {days}. {port} limanına tahmini indirilmiş maliyet: ≈ {landed}.",
    productNoLanded: "{title}. FOB {price} / {unit}, asgari sipariş {moq}, üretim {days}.",
    supplier: "{name}: {brand} üzerinde Türkiye'den tedarikçi. FOB fiyatlı katalog ve Venezuela'ya tahmini indirilmiş maliyet.",
  },
};

export default guide;
