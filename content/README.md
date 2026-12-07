# content/

Trato web sayfaları için üç dilli (es, tr, en) metinler. Her konu bir klasör, her dil bir dosya.

## Dosyalar

| Klasör | Konu |
|---|---|
| `como-funciona/` | Nasıl çalışır: alıcı akışı ve tedarikçi akışı |
| `costo-puesto/` | İndirilmiş maliyet hesabı, işlenmiş örnek |
| `incoterms/` | EXW / FOB / CFR / CIF karşılaştırması |
| `pagos/` | Ödeme kaydı ve dolandırıcılığa karşı notlar |
| `verificacion/` | Doğrulanmış tedarikçi rozeti ve değerlendirmeler |
| `preguntas/` | SSS (17 soru) |

Her klasörde `es.md`, `tr.md`, `en.md` bulunur. Toplam 18 sayfa.

## Ön bilgi (YAML)

| Alan | Anlam |
|---|---|
| `title` | Sayfa başlığı (`<title>` ve H1 ile aynı). |
| `description` | Meta açıklaması, en çok 155 karakter. |
| `slug` | URL parçası. Üç dilde de aynıdır ve klasör adına eşittir; dil önekini (`/es/`, `/tr/`, `/en/`) web ekibi ekler. |

Metin içi bağlantılar `/<slug>` biçimindedir (ör. `/costo-puesto`); dil önekini yönlendirme katmanı eklemelidir.

## Marka adı

Marka adı metinlerde asla yazılmaz; `{{brand}}` yer tutucusu kullanılır. Web `web/src/config/brand.ts` değerinden değiştirir (başlık ve açıklama dahil, yani ön bilgide de geçer). Türkçede ek alırken `{{brand}}'da`, `{{brand}}'nun` biçimi kullanılır; marka adı değişirse ekin uyumu kontrol edilmelidir.

## Biçim kuralları

- Sayı biçimi: es ve tr `1.234,56`, en `1,234.56`.
- Metinler pazarlama dili ve hukuki bağlayıcı metin içermez (kullanım şartları ve gizlilik politikası ayrı, hukukçu işi).
- Örnek sayılar açıklayıcıdır; güncel tarife değildir. `costo-puesto` iki örnek içerir ve üç dilde aynı sonucu verir (2.400 adet, FOB 3,10, 9 m³, navlun 50 USD/m³, sigorta %0,5, hizmet bedeli %1, IVA %16 — IVA tabanı CIF + vergi + hizmet bedeli): vergi %12 iken toplam 10.393,91 USD, birim ≈ 4,33 USD; vergi %40 (makarna, 1902) iken toplam 12.969,40 USD, birim ≈ 5,40 USD. Aritmetik betikle doğrulandı. Sistemdeki hesap (`estimate_landed_cost`) değişirse bu örnekler yeniden doğrulanmalıdır.
- Gümrük hizmet bedelinin doğru adı "Tasa por Determinación del Régimen Aduanero" (es); tr "gümrük rejimi belirleme bedeli", en "customs regime determination fee". Vergi GTİP alt kalemine göre, yoksa fasla göre hesaplanır; arayüz oran aralığı ve güven düzeyi gösterir. Navlun şu an düşük güvenli vekil bir referanstır; tercihli ticaret anlaşması ve muafiyet kararnameleri hesaba katılmaz.
- Ürün kuralı değişirse üç dil birlikte güncellenir. Platform taşıma/gönderim hizmeti vermez (7 Ara 2026: ortak konteyner kaldırıldı); metinler gönderimi alıcı ile tedarikçinin kendi aralarında ayarladığını söyler.
