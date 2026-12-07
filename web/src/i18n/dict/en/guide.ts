import type guideEs from "../es/guide";

/** Rehberler (/ayuda), alt bilgi, fotoğraf lisansları ve SEO metinleri. Marka adı {brand} ile doldurulur. */
const guide: typeof guideEs = {
  guide: {
    title: "Guides",
    intro: "How the landed cost in Venezuela is calculated, how payment works and what happens to an order.",
    onThisPage: "On this page",
    allGuides: "All guides",
    sections: { one: "{n} section", other: "{n} sections" },
    questions: { one: "{n} question", other: "{n} questions" },
    topics: {
      "como-funciona": "How it works",
      "costo-puesto": "Landed cost",
      incoterms: "Incoterms",
      pagos: "Payments",
      verificacion: "Verification",
      preguntas: "FAQ",
    },
    toolsTitle: "With real data",
    tryProduct: "Calculate the landed cost of a product",
    tryProductText: "Change quantity and port, see the breakdown, the duty range and its confidence.",
    tryCredits: "Photo credits",
    tryCreditsText: "Author, licence and source of every catalogue image.",
    open: "Open",
    notFound: "Guide not found",
    breadcrumb: "Guides",
  },
  footer: {
    label: "Site information",
    guides: "Guides",
    photos: "Photo credits",
    legal: "Payment happens outside the platform and {brand} does not receive money. The costs shown are estimates, not quotes.",
    language: "Language",
    fx: "Exchange rate",
  },
  credits: {
    title: "Photo credits",
    intro:
      "{brand} photographs come from Pixabay, Unsplash and Wikimedia Commons under the Pixabay Content Licence, the Unsplash Licence or Creative Commons licences. Each image is credited below with title, author, licence and source.",
    changes:
      "Images were resized and converted to JPEG; nothing else was changed. Copies of CC BY-SA images are distributed under the same licence as the original. The site's code is not subject to these licences.",
    products: "Products",
    categories: "Categories",
    count: { one: "{n} photo", other: "{n} photos" },
    cols: { photo: "Photo", title: "Title", author: "Author", license: "Licence", source: "Source", usedIn: "Used in" },
    viewSource: "View original",
    empty: "There are no photos with a recorded licence yet.",
    unknownAuthor: "Author not stated",
  },
  seo: {
    home: {
      description:
        "FOB prices and estimated landed cost at La Guaira, Puerto Cabello and Maracaibo. Turkish suppliers, purchase requests and quotes inside the chat.",
    },
    rfqs: {
      title: "Open quote requests",
      description: "Open requests from buyers in Venezuela. Turkish suppliers answer with FOB price, incoterm and lead time.",
    },
    guide: {
      title: "Import guides Turkey–Venezuela",
      description:
        "Landed cost in Venezuela, incoterms, shipping, payments and supplier verification, explained with figures and worked examples.",
    },
    credits: {
      title: "Photo credits",
      description: "Author, licence and source of every catalogue photograph: CC0, public domain, CC BY and CC BY-SA.",
    },
    product: "{title}. FOB {price} per {unit}, minimum order {moq}, lead time {days}. Estimated landed cost at {port}: ≈ {landed}.",
    productNoLanded: "{title}. FOB {price} per {unit}, minimum order {moq}, lead time {days}.",
    supplier: "{name}: Turkish supplier on {brand}. Catalogue with FOB prices and estimated landed cost in Venezuela.",
  },
};

export default guide;
