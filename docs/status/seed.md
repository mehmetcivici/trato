# Seed (içerik editörü) — 5 Ara 2026

## Teslim
- `seed/catalog.json`, `seed/credits.json`, `seed/CREDITS.md`, `seed/validate.mjs`, `seed/images/` (products + categories, her biri -thumb ile).
- Doğrulama: `node seed/validate.mjs` → 0 hata (6 uyarı: görseli olmayan ürünler).

## Sayımlar
12 kategori (her birinde 4 ürün) · 10 tedarikçi (7 verified / 2 pending / 1 none; ürün başına 3–7) · 48 ürün · 5 alıcı · 8 talep (es + tr/en çeviri) · 4 konuşma (10, 8, 7, 8 mesaj; b1–s1, b5–s1, b1–s10, b4–s3). s1 = proveedor@trato.test, b1 = comprador@trato.test.
Görsel: 42 üründe en az 1, 23 üründe 2 fotoğraf; 12 kategori kapağı. Toplam 154 dosya, 24,95 MB (sınır 35).

## Görseli olmayan ürünler (`images: []`)
pastillas-freno-delanteras, panales-bebe-talla-m, toallitas-humedas-80, amasadora-espiral-60l, preforma-pet-28g, mesa-trabajo-inox. Commons/Openverse'te lisansı uygun ve markasız/temiz uygun fotoğraf bulunamadı (diğer adaylar marka logolu — Huggies, Bosch, FRAM… — ya da alakasızdı).

## Görsel kalitesi hakkında dürüst not
Commons'ta ticari ürün fotoğrafı az; seçimler "ürün türünü gösteren en temiz açık lisanslı kare". Birebir eşleşmeyenler: aceite-de-oliva (şişe, teneke değil), espagueti (çiğ makarna mutfak tezgâhında), filtro-aceite-2 (motosiklet filtresi), amortiguador (spor/motosiklet amortisörü), silla-comedor (tasarım sandalye, dar çerçeve), gastronorm (self-servis barında GN kaplar), recipientes/porcelanato-1 (ortam fotoğrafı), chafing-dish (yalnız 500 px sürüm alınabildi), kategori kapakları (alimentos: tabakta makarna; horeca: GN raflı mutfak). Üretim için gerçek ürün çekimi yapılana kadar yer tutucu olarak düşünülmeli. İnsan yüzü içeren/marka logolu kareler elendi; crema-manos görselinde yalnız eller var.

## Lisans dağılımı (77 dosya kaydı)
CC BY-SA 4.0: 29 · CC0 (+CC0 1.0): 18 · CC BY-SA 3.0 (+3.0 de): 12 · Public domain: 9 · CC BY 2.0/2.5: 5 · CC BY-SA 2.0/2.5: 4 (sayılar `credits.json`'dan sayılabilir). CC BY / CC BY-SA görsellerde arayüzde yazar+lisans bağlantısı gösterilmeli (CREDITS.md başında not var).

## Emin olmadığım veriler
- GTİP (6 hane) tahmini; özellikle: toallitas-humedas-80 (560392 — 3307/3401 olabilir), bata-bano (620791), cocina-gas (732111), molino-martillos (843610), preforma-pet (392330), pasta-de-pimiento (200599), panales (961900), termo (961700). Gümrükçü doğrulamalı.
- FOB fiyatları ve koli ölçüleri/ağırlıkları piyasa bilgisine dayalı tahmin; tek tek tedarikçi teklifiyle doğrulanmadı. Koli yoğunluğu aralığı validate'te kontrol ediliyor (15–2500 kg/m³).
- `units_per_carton` / `carton_*` birimi: `m2` ürünlerde koli = kutu (1,44 m²); `ton`/`kg` ürünlerde balya. Tek koli = tek ürün olan ağır makinelerde koli = ahşap kafes.
- Hesaba katılmış 120 V / 60 Hz ayrıntıları ve ETL/UL maliyet-süre bilgisi (konuşma 4) genel bilgi; kesin değildir.
- Firma adları kurgusal; ilçe adlarından türetildi, gerçek bir firmayla çakışmadığı çevrimiçi aranarak doğrulanmadı.
- Çeviriler (es/tr/en) elle yazıldı; ana dili İspanyolca olan biri okumadı.
- Özellik (`specs.v`) değerleri dilden bağımsız tutuldu (sayı/kod/standart); bazı satırlarda "Sí / Evet / Yes" biçimi var.

## Dış istekler (yalnız bunlar)
- `commons.wikimedia.org/w/api.php` (arama + kategori + imageinfo) ve `upload.wikimedia.org` / `thumb.wikimedia.org` (indirme).
- `api.openverse.org/v1/images/` (arama + küçük resim) ve seçilen iki sonuç için kaynak barındırıcıdan (rawpixel, stocksnap) orijinal dosya.
- User-Agent: `TratoSeed/0.1 (local dev script)`; kişisel bilgi gönderilmedi. Commons zaman zaman 429 verdi, bekleyerek ve standart küçük resim genişlikleriyle (500/960/1280) çözüldü.
- İndirilenler `seed/_raw/` altına alındı, `sips` ile JPEG'e çevrilip küçültüldü, iş bitince silindi.

## Sözleşme notları
- `amasadora-espiral-60l` slug'ı (istenen "industrial" değil) kullanıldı; `catalog.json`'daki slug'lar tek kaynak.
- Kademe birimi: `pcs` ürünlerde fiyat paket/adet; `bolsas-polietileno-camiseta` `kg` (fiyat USD/kg), `m2` ürünlerde USD/m².
- `git commit` yapılmadı. Yükleyici (`load.mjs`) ile uyumu çalıştırılarak denenmedi (dosya arka uç ajanının).

## 6 Ara 2026
- Görselsiz 6 üründen 5'ine görsel eklendi (Commons): pastillas-freno-delanteras (Aisobrake1, CC BY-SA 4.0), panales-bebe-talla-m (Ip19216811, CC BY-SA 4.0), toallitas-humedas-80 (Headlock0225, CC BY 4.0), amasadora-espiral-60l (Pancrat, CC BY-SA 3.0), preforma-pet-28g (01x07x2022000, CC0). Hepsi tek görsel; `-thumb` dosyaları `sips` ile üretildi, kaynak dosyalar < 400 KB.
- mesa-trabajo-inox için uygun (temiz, markasız, lisanslı) fotoğraf bulunamadı; hâlâ `images: []`.
- olla-industrial-40l-2 aynı dosyanın kopyasıydı (bayt bayt aynı); yerine Commons "Cooking pots" (Poecus, PD) kondu. Başka mevcut görsel değiştirilmedi.
- Sınırda/zayıf kalanlar: aceite-de-oliva (şişe), espagueti (mutfak tezgâhı), filtro-aceite-2 (motosiklet), gastronorm (self-servis bar), chafing-dish (500 px), cubo-basura-2, toallitas (kenarda "mamia" yazısı kısmen görünür), amasadora (küçük VMI logosu görünür), pastillas (motosiklet tipi balata, düz zemin).
- Commons API istek sınırı (429/HTML hata) nedeniyle arama kapsamı sınırlı kaldı. `load.mjs` çalıştırılmadı; yükleme yöneticide.
- Toplam: 2 görselli ürün 23, görselsiz 1 (164 dosya, 26,33 MB).

## 7 Ara 2026 — stüdyo fotoğrafları
- Kaynak: Pixabay ve Unsplash resmî API'leri (`seed/pixabay.mjs`, `seed/unsplash.mjs`); tüm ürün görselleri `seed/fit.py` ile 1280 × 960 (4:3) + `-thumb`. Ürün görselleri: Pixabay 51, Unsplash 8, eski Wikimedia 3 (amortiguador, filtro-aceite, escritorio); kategori kapakları değişmedi. 48 ürünün hepsi görselli, 14'ü 2 görselli; `seed/images` 148 dosya, 12,6 MB.
- Fotoğrafı bulunamayan 16 ürün aynı kategori ve tedarikçide değiştirildi (slug, metinler, GTİP, fiyat, koli yeniden yazıldı): cubo-basura→pinzas-ropa-plasticas, bata-bano→toalla-peshtemal-algodon, juego-sabanas→almohada-microfibra-50x70, pintura-interior→fregadero-inox-doble-poza, pastillas-freno→disco-freno-ventilado-delantero, toallitas→panuelos-faciales-caja, detergente-polvo→pastillas-lavavajillas, cocina-gas→encimera-gas-4-quemadores, molino-martillos→equipo-presion-hidroforo-24l, amasadora→motobomba-diesel-3-pulgadas, ropero→butaca-tapizada-capitone, bolsas-polietileno→bolsas-opp-solapa-adhesiva, preforma-pet→envase-redondo-pp-con-tapa, chafing-dish→juego-cubiertos-inox-5-piezas, gastronorm→bol-mezclador-inox, mesa-trabajo→colador-malla-inox. `recipientes-plasticos-set` slug'ı aynı, metni fotoğrafa göre (3'lü yuvarlak set) güncellendi. b5 horeca talebi gastronorm yerine paslanmaz karıştırma kasesine çevrildi.
- `validate.mjs` lisans kalıbına "Pixabay Content License" ve "Unsplash License" eklendi. CREDITS.md yeniden üretildi; Pixabay başlıkları "Pixabay <id>: ilk 4 etiket" biçiminde kısaltıldı.
- Zayıf kalanlar: hervidor (paslanmaz ama kuğu boyunlu, tabanında küçük marka), jabon-laurel (72 % HUILE damgalı Marsilya sabunu), jabon-oliva (ahşap masada), amortiguador (spor amortisör), azulejo (doku), escritorio (yaşam tarzı karesi, bacaklar kırpık), harina (jüt çuval). Motobomba fotoğrafında marka etiketleri bulanıklaştırıldı.
- `load.mjs` çalıştırılmadı; yükleme ve web denetimi yöneticide.
