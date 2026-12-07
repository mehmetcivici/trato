/**
 * Hata/boş durum metinleri ayrı dosyada: istemci tarafındaki hata sınırı (error.tsx)
 * yalnız bunu içe aktarır, tüm sözlüğü pakete almaz.
 */
export const states = {
  es: {
    errorTitle: "No se pudo cargar esta sección",
    errorText: "Revise su conexión e intente de nuevo. Sus datos no se perdieron.",
    notFound: "Página no encontrada",
    notFoundText: "El enlace puede estar incompleto o la página ya no existe.",
    noImage: "Sin foto",
    retry: "Reintentar",
  },
  tr: {
    errorTitle: "Bu bölüm yüklenemedi",
    errorText: "Bağlantınızı kontrol edip tekrar deneyin. Verileriniz kaybolmadı.",
    notFound: "Sayfa bulunamadı",
    notFoundText: "Bağlantı eksik olabilir ya da sayfa artık yok.",
    noImage: "Fotoğraf yok",
    retry: "Tekrar dene",
  },
  en: {
    errorTitle: "This section could not load",
    errorText: "Check your connection and try again. Your data is safe.",
    notFound: "Page not found",
    notFoundText: "The link may be incomplete or the page no longer exists.",
    noImage: "No photo",
    retry: "Retry",
  },
};
