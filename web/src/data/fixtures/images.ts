/**
 * public/fixtures/ altına kopyalanmış gerçek ürün fotoğrafları (kaynak: seed/images,
 * lisanslar seed/CREDITS.md). Yol biçimi Storage ile aynıdır: küçük sürüm `<ad>-thumb.jpg`.
 * Listede olmayan ürün "görsel yok" durumunda gösterilir (düz zemin + ürün adı).
 */
export const FIXTURE_IMAGES: Record<string, string[]> = {
  "aceite-de-oliva-5l": ["fixtures/aceite-de-oliva-5l-1.jpg"],
  "detergente-polvo-3kg": ["fixtures/detergente-polvo-3kg-1.jpg", "fixtures/detergente-polvo-3kg-2.jpg"],
  "espagueti-500g": ["fixtures/espagueti-500g-1.jpg"],
  "grifo-lavamanos-monomando": ["fixtures/grifo-lavamanos-monomando-1.jpg", "fixtures/grifo-lavamanos-monomando-2.jpg"],
  "harina-de-trigo-50kg": ["fixtures/harina-de-trigo-50kg-1.jpg"],
  "hervidor-electrico-17l": ["fixtures/hervidor-electrico-17l-1.jpg", "fixtures/hervidor-electrico-17l-2.jpg"],
  "juego-sabanas-queen": ["fixtures/juego-sabanas-queen-1.jpg"],
  "pasta-de-pimiento-4500g": ["fixtures/pasta-de-pimiento-4500g-1.jpg"],
  "porcelanato-60x60": ["fixtures/porcelanato-60x60-1.jpg", "fixtures/porcelanato-60x60-2.jpg"],
  "recipientes-plasticos-set": ["fixtures/recipientes-plasticos-set-1.jpg", "fixtures/recipientes-plasticos-set-2.jpg"],
  "termo-acero-1l": ["fixtures/termo-acero-1l-1.jpg", "fixtures/termo-acero-1l-2.jpg"],
  "toalla-algodon-70x140": ["fixtures/toalla-algodon-70x140-1.jpg", "fixtures/toalla-algodon-70x140-2.jpg"],
  "vajilla-porcelana-24p": ["fixtures/vajilla-porcelana-24p-1.jpg", "fixtures/vajilla-porcelana-24p-2.jpg"],
};
