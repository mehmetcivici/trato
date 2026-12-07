---
title: "İndirilmiş maliyet nasıl hesaplanır"
description: "Venezuela limanına indirilmiş tahmini birim maliyetin kalemleri, adım adım işlenmiş örnekler ve hesaba dahil olmayan masraflar ile avantajlar."
slug: "costo-puesto"
---

# İndirilmiş maliyet nasıl hesaplanır

Tedarikçinin FOB fiyatı, malın Venezuela'ya vardığında size neye mal olduğunu göstermez. {{brand}} her FOB fiyatının yanında **varış limanına indirilmiş tahmini birim maliyeti** (örneğin La Guaira) gösterir. Bu sayfa maliyetin neyden oluştuğunu ve nasıl hesaplandığını anlatır.

Bu bir tahmindir. Tedarikçinin ya da {{brand}}'nun verdiği bir teklif veya taahhüt değildir.

## Hesabın kalemleri

1. **Mal bedeli (FOB).** Miktar çarpı FOB birim fiyatı. Tedarikçi miktar kademeli fiyat girmişse miktarınıza uyan kademenin fiyatı kullanılır.
2. **Navlun (tahmini).** Hacme göre hesaplanır. Tedarikçinin girdiği koli başına adet ve koli hacminden siparişin m³'ü bulunur. Bu m³, rotanın m³ başına navlunuyla çarpılır (konteyner navlunu bölü konteynerin kullanılabilir m³'ü). 40 fit High Cube konteynerde yaklaşık 68 m³, 20 fitte yaklaşık 28 m³ kullanılabilir. Miktar büyükse hesap tam konteynerler, artan hacim parsiyel yük (LCL) üzerinden yapılır. Navlun değeri şu an düşük güvenli bir referanstır ("Neler tahmindir" bölümüne bakın). {{brand}} taşıma satmaz ve organize etmez: sevkiyatı alıcı ve tedarikçi kendi aralarında ayarlar; bu navlun karşılaştırma ve planlama içindir.
3. **Sigorta.** Mal artı navlun üzerinden bir yüzde (örneklerde %0,5).
4. **CIF değeri.** Mal + navlun + sigorta. Gümrük vergisinin hesaplandığı tutar budur.
5. **Gümrük vergisi.** CIF değerine uygulanan, ürünün gümrük tarife koduna (GTİP/HS) bağlı bir yüzdedir. Sistem elindeki en özel oranı kullanır: kayıtlıysa **alt kalem** (kodun ilk 4 veya 6 hanesi) oranı; yoksa **fasıl** (ilk 2 hane) oranı; o da yoksa %15 varsayılan oran (aralık %0–40). Yüzdenin yanında ekranda olası **oran aralığı** ve bir **güven düzeyi** (yüksek, orta, düşük) gösterilir. Aralık varsa birim maliyet "X ile Y arası" olarak yazılır. Örnek: makarna (alt kalem 1902) %40. Gümrükte geçerli olan oran uygulanır; kesin sınıflandırmayı gümrük yapar.
6. **Gümrük rejimi belirleme bedeli** (Tasa por Determinación del Régimen Aduanero). CIF değerinin %1'i. Ürün sayfasında "gümrük rejimi belirleme bedeli" olarak görünür.
7. **IVA.** %16; CIF değeri + gümrük vergisi + gümrük rejimi belirleme bedeli toplamı üzerinden.
8. **Toplam ve birim maliyet.** Yukarıdakilerin toplamı, miktara bölünür.

Sonuç dolar olarak ve hesaplama anındaki resmî BCV kuruyla bolívar olarak (kur tarihiyle birlikte) gösterilir. Bolívar tutarı, dolar toplamının o kurla çarpımıdır.

## İşlenmiş örnek

Örnek verileri (açıklayıcı değerler, güncel tarife değildir; %12 gümrük vergisi bir örnek değerdir):

- Sipariş: 2.400 adet, FOB 3,10 USD/adet.
- Ambalaj: kolide 12 adet, yani her biri 0,045 m³ olan 200 koli.
- Rota: Mersin → La Guaira, 40HC konteyner; varsayılan navlun 3.400 USD, 68 m³ kullanılabilir hacim, yani m³ başına 50 USD. Bu, örnek için yuvarlak bir sayıdır; sistemin kullandığı referans değildir.
- Sigorta %0,5, gümrük vergisi %12, gümrük rejimi belirleme bedeli %1, IVA %16.

| Kalem | Hesap | USD |
|---|---|---:|
| Mal bedeli FOB | 2.400 × 3,10 | 7.440,00 |
| Hacim | 200 koli × 0,045 m³ | 9 m³ |
| Tahmini navlun | 9 m³ × 50 | 450,00 |
| Sigorta | %0,5 × (7.440,00 + 450,00) | 39,45 |
| **CIF değeri** | 7.440,00 + 450,00 + 39,45 | **7.929,45** |
| Gümrük vergisi | %12 × 7.929,45 | 951,53 |
| Gümrük rejimi belirleme bedeli | %1 × 7.929,45 | 79,29 |
| IVA matrahı | 7.929,45 + 951,53 + 79,29 | 8.960,27 |
| IVA | %16 × 8.960,27 | 1.433,64 |
| **La Guaira'ya indirilmiş toplam** | 8.960,27 + 1.433,64 | **10.393,91** |
| **Birim maliyet** | 10.393,91 ÷ 2.400 | **≈ 4,33** |

FOB 3,10 iken tahmini indirilmiş maliyet adet başına yaklaşık 4,33 USD'dir; yani yaklaşık %40 fazla. Tutarlar her satırda kuruşa yuvarlanır.

### Aynı sipariş, %40 gümrük vergisiyle

Ürün makarna (alt kalem 1902, vergi %40) olsaydı ve geri kalan her şey aynı kalsaydı, yalnız gümrük vergisi ve ona bağlı kalemler değişir:

| Kalem | Hesap | USD |
|---|---|---:|
| CIF değeri | yukarıdakiyle aynı | 7.929,45 |
| Gümrük vergisi | %40 × 7.929,45 | 3.171,78 |
| Gümrük rejimi belirleme bedeli | %1 × 7.929,45 | 79,29 |
| IVA matrahı | 7.929,45 + 3.171,78 + 79,29 | 11.180,52 |
| IVA | %16 × 11.180,52 | 1.788,88 |
| **La Guaira'ya indirilmiş toplam** | 11.180,52 + 1.788,88 | **12.969,40** |
| **Birim maliyet** | 12.969,40 ÷ 2.400 | **≈ 5,40** |

Gümrük vergisi %12'den %40'a çıkınca birim maliyet 4,33'ten 5,40 USD'ye çıkar: FOB'un yaklaşık %74 üstü. Tedarikçinin girdiği gümrük tarife kodunun önemi buradan gelir.

## Neler tahmindir

- **Navlun.** Şu an **düşük güvenli** bir piyasa referansıdır: Türkiye çıkışlı konteyner için yayımlanmış, tarihli bir fiyat bulunamadı; bu yüzden Venezuela'ya giden başka rotaların teklifleri referans alınır. Ürün sayfasında bu referansın tarihi ve güven düzeyi görünür. Armatör teklifi ya da garanti edilmiş bir fiyat değildir; tedarikçiyle ya da nakliye acentenizle teyit edin.
- **Gümrük vergisi.** Alt kalem veya fasıl bazında, aralığı ve güven düzeyiyle birlikte bir referans orandır. Tarifede yapılan bazı yakın tarihli değişiklikler hesaba girmemiş olabilir. Kesin sınıflandırmayı gümrük yapar.
- **Gümrük rejimi belirleme bedeli ve IVA.** Yukarıdaki referans yüzdelerdir (%1 ve %16).
- **Hacim.** Tedarikçinin girdiği ambalaj verisinden çıkar. Veri değişirse tahmin de değişir. Veri yoksa navlun ve sigorta hesaplanamaz.
- **Kur.** Hesap anındaki BCV kurudur ve değişir.

## Neler dahil değildir

- **Tercihli ticaret anlaşmaları.** Türkiye ile Venezuela arasındaki ticaret anlaşması, menşe belgesi sunulduğunda bazı ürünlerde gümrük vergisini düşürebilir; hesap bunu uygulamaz.
- **Muafiyet kararnameleri.** Venezuela belirli kodlar için gümrük vergisinin ve IVA'nın bir kısmını kararnameyle, dönemler hâlinde muaf tutmuştur. Hesap bunları dikkate almaz; ürününüz kapsama giriyorsa gerçek maliyet daha düşük olabilir.
- Venezuela içi nakliye (limandan depoya).
- Gümrük müşaviri ya da gümrük acentesi ücreti.
- Liman ve terminal masrafları, ardiye, demuraj, konteyner boşaltma (desolidasyon).
- Ürününüzün gerektirebileceği ön izin, kayıt ve sertifikalar.
- Incoterm EXW ise Türkiye içinde limana kadar nakliye.
- Ödemenizin banka masrafları ve finansman maliyeti.

Operasyonunuzun gerçek maliyeti için bu kalemleri tahmine ekleyin ve gümrük müşavirinizle doğrulayın.
