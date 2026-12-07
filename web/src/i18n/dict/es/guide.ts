/** Rehberler (/ayuda), alt bilgi, fotoğraf lisansları ve SEO metinleri. Marka adı {brand} ile doldurulur. */
const guide = {
  guide: {
    title: "Guías",
    intro: "Cómo se calcula el costo puesto en Venezuela, cómo se paga y qué pasa con un pedido.",
    onThisPage: "En esta página",
    allGuides: "Todas las guías",
    sections: { one: "{n} sección", other: "{n} secciones" },
    questions: { one: "{n} pregunta", other: "{n} preguntas" },
    topics: {
      "como-funciona": "Cómo funciona",
      "costo-puesto": "Costo puesto",
      incoterms: "Incoterms",
      pagos: "Pagos",
      verificacion: "Verificación",
      preguntas: "Preguntas frecuentes",
    },
    toolsTitle: "Con datos reales",
    tryProduct: "Calcule el costo puesto de un producto",
    tryProductText: "Cambie cantidad y puerto, vea el desglose, el rango del arancel y su confianza.",
    tryCredits: "Fotografías y licencias",
    tryCreditsText: "Autor, licencia y fuente de cada imagen del catálogo.",
    open: "Abrir",
    notFound: "Guía no encontrada",
    breadcrumb: "Guías",
  },
  footer: {
    label: "Información del sitio",
    guides: "Guías",
    photos: "Fotografías y licencias",
    legal: "El pago se hace fuera de la plataforma y {brand} no recibe dinero. Los costos mostrados son estimaciones, no cotizaciones.",
    language: "Idioma",
    fx: "Tipo de cambio",
  },
  credits: {
    title: "Fotografías y licencias",
    intro:
      "Las fotografías de {brand} provienen de Pixabay, Unsplash y Wikimedia Commons, bajo la Licencia de Contenido de Pixabay, la Licencia de Unsplash o licencias Creative Commons. Cada imagen se atribuye abajo con título, autor, licencia y fuente.",
    changes:
      "Las imágenes se redimensionaron y se convirtieron a JPEG; no se hizo ningún otro cambio. Las copias de imágenes CC BY-SA se distribuyen bajo la misma licencia que el original. El código del sitio no queda sujeto a esas licencias.",
    products: "Productos",
    categories: "Categorías",
    count: { one: "{n} fotografía", other: "{n} fotografías" },
    cols: { photo: "Foto", title: "Título", author: "Autor", license: "Licencia", source: "Fuente", usedIn: "Se usa en" },
    viewSource: "Ver original",
    empty: "Todavía no hay fotografías con licencia registrada.",
    unknownAuthor: "Autor no indicado",
  },
  seo: {
    home: {
      description:
        "Precios FOB y costo estimado puesto en La Guaira, Puerto Cabello y Maracaibo. Proveedores de Turquía, solicitudes de compra y cotizaciones en el chat.",
    },
    rfqs: {
      title: "Solicitudes de cotización abiertas",
      description:
        "Solicitudes abiertas de compradores en Venezuela. Los proveedores de Turquía responden con precio FOB, incoterm y plazo de entrega.",
    },
    guide: {
      title: "Guías de importación Turquía–Venezuela",
      description:
        "Costo puesto en Venezuela, incoterms, envío, pagos y verificación de proveedores, explicados con cifras y ejemplos calculados.",
    },
    credits: {
      title: "Fotografías y licencias",
      description: "Autor, licencia y fuente de cada fotografía del catálogo: CC0, dominio público, CC BY y CC BY-SA.",
    },
    product: "{title}. FOB {price} por {unit}, pedido mínimo {moq}, producción en {days}. Costo estimado puesto en {port}: ≈ {landed}.",
    productNoLanded: "{title}. FOB {price} por {unit}, pedido mínimo {moq}, producción en {days}.",
    supplier: "{name}: proveedor de Turquía en {brand}. Catálogo con precios FOB y costo estimado puesto en Venezuela.",
  },
};

export default guide;
