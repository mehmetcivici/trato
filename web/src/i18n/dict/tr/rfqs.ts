import type es from "../es/rfqs";

const rfqs: typeof es = {
  rfq: {
    title: "Teklif talepleri",
    intro:
      "Venezuela'daki alıcılar ihtiyaçlarını yazar. Tedarikçi alıcıya ancak bir talebe sohbette teklifle yanıt vererek ulaşabilir.",
    qty: "Miktar",
    target: "Hedef fiyat",
    dest: "Varış",
    neededBy: "Gereken tarih",
    quotesCol: "Teklifler",
    quotes: { one: "{n} teklif", other: "{n} teklif" },
    noQuotes: "Teklif yok",
    buyer: "Alıcı",
    buyerIn: "{region}",
    verifiedBuyer: "doğrulanmış",
    published: "Yayınlandı",
    category: "Kategori",
    new: "Talep yayınla",
    empty: "Bu kategoride açık talep yok.",
    emptyHint: "Kendi talebinizi yayınlayın; doğrulanmış tedarikçiler teklifle yanıt verir.",
    perUnit: "{price}/{unit}",
    form: {
      title: "Yeni talep",
      intro: "Ürünü ölçü, malzeme ve ambalajıyla anlatın. Talep şirket adınız olmadan yayınlanır.",
      fTitle: "Ne arıyorsunuz",
      fTitleHint: "Örn.: El havlusu 50×90 cm, 450 g/m²",
      fDetails: "Ayrıntılar",
      fDetailsHint: "Renkler, sertifikalar, etiket, sevkiyat şekli…",
      fCategory: "Kategori",
      fQty: "Miktar",
      fUnit: "Birim",
      fTarget: "Hedef FOB fiyat (birim başına USD)",
      fDest: "Varış limanı",
      fNeededBy: "Gereken tarih",
      submit: "Talebi yayınla",
      submitting: "Yayınlanıyor…",
      errTitle: "4 ile 160 karakter arası yazın.",
      errQty: "Sıfırdan büyük bir miktar girin, örneğin 1.000 ya da 2,5.",
      errTarget: "Fiyat okunamadı. Şöyle yazın: 1,25 ya da 1.250,50.",
      errGeneric: "Yayınlanamadı. Tekrar deneyin.",
      done: "Talep yayınlandı.",
    },
  },
};

export default rfqs;
