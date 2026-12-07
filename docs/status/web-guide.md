# Web — rehber, alt bilgi, lisanslar, SEO, kur ucu (5 Ara 2026)

## Yapılanlar
- **İçerik düzeltmesi** (`content/costo-puesto|como-funciona|preguntas`, 3 dil + `content/README.md`): önce → sonra
  - "tasa de aduana / gümrük hizmet bedeli / customs service fee" → "Tasa por Determinación del Régimen Aduanero" (tr: gümrük rejimi belirleme bedeli, en: customs regime determination fee).
  - "vergi fasıl (2 hane) oranı" → alt kalem (4/6 hane), yoksa fasıl, yoksa %15 varsayılan (0–40); ekranda oran aralığı + güven düzeyi; örnek makarna 1902 %40.
  - navlun "tarife/garanti değil" → açıkça "şu an düşük güvenli vekil referans (Türkiye çıkışlı kaynaklı fiyat yok)"; örnekteki 3.400 $ "yuvarlak örnek sayı, sistem referansı değil".
  - "Neler dahil değil"e eklendi: tercihli ticaret anlaşması ve muafiyet kararnameleri hesaba katılmıyor (gerçek maliyet düşük olabilir); "yakın tarihli tarife değişiklikleri girmemiş olabilir".
  - IVA tabanı CIF + vergi + hizmet bedeli (zaten böyleydi, açıkça yazıldı). İkinci örnek (%40, makarna): CIF 7.929,45 · vergi 3.171,78 · taban 11.180,52 · IVA 1.788,88 · toplam 12.969,40 · birim ≈ 5,40; üç dilde aynı. İlk örnek (10.393,91 / 4,33) yeniden doğrulandı; aritmetik betikle (scratchpad `calc.mjs`) doğrulandı.
- **Rehber**: `/[lang]/ayuda` (dizin, yoğun satır listesi) ve `/[lang]/ayuda/[slug]` (7 konu × 3 dil). Bağımlılıksız Markdown ayrıştırıcı `src/lib/markdown.ts`, içerik `src/lib/guide.ts` (`use cache`; `content/` yolu `CONTENT_DIR` ya da `../content`). Sol yapışkan sütun: rehber listesi + "Bu sayfada"; mobilde sekmeler + kapalı içindekiler. SSS `<details>`. Maliyet rehberinde ve ortak konteyner rehberinde "Gerçek veriyle" bağlantıları (hesaplayıcılı ürün — makarna, konteyner panosu, lisanslar).
- **Alt bilgi** `components/shell/site-footer.tsx`: rehber bağlantıları, lisanslar, BCV kuru + tarih, dil seçimi, yasal not; mobilde alt gezinme için alt boşluk.
- **/[lang]/creditos**: `product_images.credit` + `categories.image_credit` (anon, `use cache` saatlik) → 77 satır, küçük görsel, başlık, yazar, lisans (bağlantılı), kaynak, kullanıldığı yer; lisans dağılımı özeti; değişiklik/aynı lisans notu (CC BY-SA).
- **SEO**: `lib/seo.ts` (`pageMeta`: başlık ≤60 toplam, açıklama ≤155, kanonik, hreflang es/tr/en/x-default=es, OG/Twitter; ürün sayfasında ürün görseli), `app/sitemap.ts` (210 adres: statik + 48 ürün + 10 tedarikçi vitrini × 3 dil, hreflang), `app/robots.ts`, JSON-LD: Organization + WebSite(SearchAction) layout gövdesinde; Product + Offer (FOB USD, MOQ, satıcı) ürün sayfasında; BreadcrumbList + FAQPage (18 soru) rehberde. `NEXT_PUBLIC_SITE_URL`.
- **`POST /api/fx/refresh`**: `lib/fx-refresh.ts` (saf mantık) + route. CRON_SECRET yok → 503; Bearer yok/yanlış → 401 (sabit süreli karşılaştırma); dolarapi `promedio`, 8 sn zaman aşımı, biçim denetimi, ±%20 sapma → 422, `fx_rates`'e `source='BCV (dolarapi)'`. İstekte yalnız genel başlıklar gider.

## Doğrulama
- `npm run typecheck` temiz; `npm run lint` benim dosyalarımda temiz (3 uyarı başka ajanların betikleri); `npm test` **49/49** (çeviri 5 + kur ucu 16: başarılı, bozuk gövde ×7, JSON değil, 5xx/ağ, ±%20 sınır, kayıt yok, depo hatası, yetki + markdown/content 28: 21 dosya başlık ≤52, açıklama ≤155, kalıntı yer tutucu yok, bağlantı hedefleri, üç dilde aynı yapı).
- `node scripts/check-guide.mjs` (gerçek Chrome, 3100 + yerel Supabase) → **926 geçti, 0 başarısız**: 21 rehber sayfası 200 (390+1440), `{{brand}}` kalıntısı yok, yatay taşma yok, başlık ≤60 (en uzun 52 + marka dahil ≤60), açıklama ≤155 (en uzun 150), her halka açık sayfada kanonik + 4 hreflang + OG/Twitter, JSON-LD geçerli ve beklenen tipte, ürün Offer alanları, FAQPage 18 soru; sitemap tüm 48 ürün ve 10 tedarikçiyi 3 dilde içeriyor; robots özel alanları kapatıyor, `/proveedores/` açık; alt bilgi 7+1 bağlantı, 3 dil, BCV, mobilde son satır alt gezinmeyle çakışmıyor; /creditos 77 satır, küçük görseller 200.
- `/api/fx/refresh`: yetkisiz 401, yanlış anahtar 401, GET 405; doğru anahtarla **gerçek çağrı** dolarapi'ye gitti (200, 935,4819), `fx_rates`'e yeni satır yazıldı (kaynak "BCV (dolarapi)"). Test sırasında kur değişmediği için aynı değerde birkaç satır eklendi (id 16–20). Aşırı sapma yalnız birim testte denendi.
- Ekran görüntüleri `docs/shots/web-guide-{indice,costo,costo-tr,faq,creditos,pie}-{390,1440}.png`; gözle bakıldı.
- Dev'de "uncached data / URL data during prerendering" hataları bulundu ve düzeltildi (`use cache` + `params` Suspense'li).

## Ortak dosyalardaki eklemeler / değişiklikler
- `i18n/dict/*/index.ts`: `...guide` (yeni ad alanları `guide`, `footer`, `credits`, `seo`).
- `components/shell/app-shell.tsx`: `<SiteFooter>`; `main` alt boşluğu `pb-20 lg:pb-12` → `pb-6 lg:pb-12` (alt boşluğu alt bilgi taşıyor). **Değişiklik, ekleme değil.**
- `app/[lang]/layout.tsx`: `metadataBase`, gövdeye Organization/WebSite JSON-LD; **kaldırıldı**: tüm sayfalara ana sayfayı işaret eden `alternates.languages` (özel sayfalarda yanlış hreflang veriyordu; halka açık sayfalar kendi hreflang'ını üretiyor).
- Ana sayfa, contenedores, solicitudes, producto `generateMetadata` → `pageMeta`; ürün sayfasına Product JSON-LD.
- `web/package.json` `test` betiği yeni iki test dosyasını da çalıştırır; `.env.example`: `CRON_SECRET`, `NEXT_PUBLIC_SITE_URL`. `.env.local`'a yerel deneme için `CRON_SECRET` eklendi (gizli, depoya girmez).

## Doğrulanmayanlar / notlar
- `next build` çalıştırılmadı (kural gereği); sitemap/rehber/credits sayfalarının üretim derlemesindeki statikleşmesi yalnız dev'de görüldü.
- `/proveedores/[slug]` sayfası başka ajanda; sitemap'te adresi var, sayfa içeriği/meta'sı doğrulanmadı (`pageMeta` + `t.seo.supplier` şablonu hazır). Robots'taki `proveedor/`, `admin/`, `notificaciones` yolları ilgili ajanların rota adlarına göre varsayım.
- `content/` yolu `process.cwd()/../content`; yalnız `web/` dağıtılırsa `CONTENT_DIR` gerekir.
- BCV'nin "fecha valor"u saklanmıyor (şemada sütun yok); `fetched_at` = çekim zamanı.
- Navlun hâlâ vekil/düşük güvenli; içerik bunu söylüyor ama gerçek forwarder teklifi gelince güncellenmeli.
