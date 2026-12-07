# Pazar araştırması ve bekleyen kararlar için karar notu

Hazırlanma tarihi: 6 Aralık 2026. Yöntem: yalnız genel konu terimleriyle web araması; sonuçlar çoğunlukla arama özeti düzeyinde okundu, birçok PDF/resmî metin okunamadı (okunamayanlar işaretli). Hukuki tavsiye değildir. Etiketler: **[doğrulandı]** = sayfa/özet kaynağı açıkça söylüyor; **[ikincil]** = blog/satıcı/haber; **[doğrulanamadı]** = kaynak bulunamadı; **[öneri]** = benim tasarım önerim, olgu değil.

## Yönetici özeti (10 satır)

1. Türkiye'nin Venezuela'ya 2025 ihracatı 197,11 milyon USD (UN COMTRADE); en büyük kalemler un/değirmencilik (27,86 M), tahıl-süt müstahzarları (19,18 M), sabun-yağlayıcı (16,97 M), et-balık müstahzarı (14,13 M), makine (12,12 M). https://tradingeconomics.com/turkey/exports/venezuela (güncelleme Kas 2026). Kaynaklar arası toplam farkı büyük (TİM: 2024 için 306,9 M).
2. Türk ihracatçıyı Venezuelalı alıcıyla buluşturan, Venezuela'ya özgü (landed cost, konsolidasyon, İspanyolca RFQ) hazır bir rakip bulunamadı; en yakın olan TurkishExporter'ın İspanyolca RFQ dizinidir, o da toplam maliyet/konsolidasyon/ödeme sunmuyor (sayfalarda görünmüyor). https://www.turkishexporter.com.tr/es/rfq/exportar-importar/venezuela/
3. Ödeme: OFAC GL 57 (14-04-2026) BCV ve üç devlet bankasıyla işlemleri kısmen açtı; ama pratikte muhabir banka reddi ve USDT kullanımı sürüyor. Platform dışı ödeme tasarımı gerçeğe uygun; ancak yaptırım/uyarı katmanı şart. https://www.criptonoticias.com/mercados/llegaron-dolares-efectivo-venezuela-acceso-limitado/
4. Navlun vekil değeri (40HC 7.300 USD) Türkiye çıkışı için kaynaklı doğrulanamadı; Çin→Venezuela 2026 teklifleri 10.300-11.700 USD, küresel Drewry endeksi 4.032 USD (26-11-2026). 7.300 "makul bir orta nokta" ama teklif gelene kadar düşük güven.
5. Ücret modeli için erken aşamada öneri: komisyonsuz lansman + tedarikçiden düşük sabit doğrulama/üyelik + konteyner koordinasyon ücreti. Ödeme dışarıda olduğu için işlem komisyonu takip edilemez.
6. Konteyner dolmazsa için LCL dönüşümü/bekleme/iptal üçlüsü; konsolidatör iptal-kapora uygulamaları için kaynak bulunamadı; kural tasarımı [öneri] ve forwarder sözleşmesiyle uyumlu olmalı.
7. Doğrulama: Türkiye'de e-Devlet üzerinden TİM üyelik belgesi doğrulama, Ticaret Sicil Gazetesi ve MERSİS sorgusu var; asgari süreç bunlarla kurulabilir (resmî sayfaların canlı kontrolü gerekli).
8. Yaptırım: ABD EO 13884 "Venezuela Hükümeti"ni geniş tanımlıyor ve ikincil yaptırım mümkün (kural olarak keyfi); alıcının kamu bağlantısı taraması zorunlu uyarı olmalı. AB rejimi 69 kişi + silah/iç baskı malzemesi ambargosu, 10-01-2027'ye kadar uzatılmış.
9. Marka "Trato" aynı adla en az 4 farklı ticari kullanım buldu (indirim uygulaması, Nikaragua pazaryeri, Brezilya C2C, sözleşme yazılımı); kalıcı ad için dikkat. Bu tescil araştırması DEĞİLDİR.
10. Açılış kategorisi: talep kanıtı gıdada (makarna/un), ama gıda/kozmetikte alıcıya Registro Sanitario yükü var; düşük mevzuat sürtünmeli (tekstil, mobilya, yapı/tesisat, plastik) ile ikili açılış önerilir.

---

## Karar 1 — Ücret/komisyon modeli

**Seçenekler**

| | Seçenek | Artı | Eksi |
|---|---|---|---|
| A | Komisyonsuz lansman + tedarikçiden yıllık doğrulama/üyelik (sabit) | Ödeme dışarıda olduğundan sızıntı sorunu yok; basit; doğrulama iş yükünü karşılar | Gelir küçük; tedarikçi "neden ödüyorum" der, alıcı hacmi yoksa |
| B | A + konteyner/konsolidasyon koordinasyon ücreti (navlun payı üzerine sabit % ya da m³ başına USD) | Platformun ayırt edici işi (ortak konteyner) gelir getirir; ödeme platformda olmasa da navlun faturası takip edilebilir | Forwarder'la doğrudan anlaşmaya kaçma; hukuki/yükümlülük riski (NVOCC gibi görülme) |
| C | İşlem komisyonu (teklif kabulünde % 1-3, beyan esaslı) | Ölçeklenir | Ödeme platform dışı: beyan dürüstlüğüne bağlı, denetlenemez; alıcı-tedarikçi iletişim yoksa baypas |

**Piyasa referansları.** Alibaba Trade Assurance için satıcıdan sipariş başına %3 işlem ücreti, alıcıdan ücret yok (eski bir Alibaba sayfası; oran değişmiş olabilir): https://activity.alibaba.com/ggs/trade_assurance.html [ikincil: tarih belirsiz]. Aynı program için başka bir kaynak %5-8 komisyon diyor (Sharetribe, çelişkili, bloga dayalı): https://www.sharetribe.com/how-to-build/website-like-alibaba/. eMarketer Alibaba'nın komisyon almayıp yıllık üyelik aldığını söylüyor: https://www.emarketer.com/content/a-guide-to-the-top-3-b2b-marketplaces-amazon-business-alibaba-and-thomas ; ABD satıcıları için aylık 166 USD (Basic) - 1.833 USD (Verified Supplier) ikincil bir aktarımdır, güncel resmî fiyat doğrulanamadı. Güney Kore'de Premium üyelere %2'ye indirimli işlem ücreti kampanyası (Aralık 2025): https://seller.alibaba.com/kr/usage-guidelines/seller-policy-updates-july-2026-ko (bölgesel). TurkishExporter üyelik kademeleri: Free, Approved, Gold, Platinum, Premium; Premium için 8.000 (USD) görünüyor ama sayfa düzensiz, canlıdan teyit edin: https://www.turkishexporter.com.tr/tr/membership-package/ [ikincil/şüpheli]. Escrow.com'un klasik tarifesi ~%3,25 (≤5.000 USD), 5.000-25.000 USD arası 162,50 USD + %0,26, 25.000 USD üstü %0,89 (üçüncü taraf yardım sayfası, eski olabilir): https://support.audiogon.com/hc/en-us/articles/360038649912-Using-Escrow-com-As-Payment-Method ; uluslararası banka havalesi için ek ücret: https://www.escrow.com/fee-calculator. Made-in-China ve TradeKey ücretleri bulunamadı [doğrulanamadı].

**Öneri:** A ile başla, B'yi ilk gerçek konteyner kapandığında aç; C'yi yapma (ödeme dışarıda). Rakamlar [öneri]: ilk 6-9 ay tedarikçi ücretsiz/"kurucu üye"; sonra doğrulama için yıllık sabit ücret (rakamı ilk 20 tedarikçiyle sınayarak belirle); konteynerde m³ başına sabit koordinasyon ücreti, navlun faturasının dökümünde ayrı satır. **Güven: orta-düşük** (gelir rakamları kaynaklı değil).

**Gerekçe:** Escrow/komisyon ancak parayı tutarsanız uygulanır; kararınız "ödeme dışarıda, kayıt içeride". Geriye abonelik/doğrulama ve lojistik hizmet kalır. Hukuki: parayı platform tutmuyorsa ödeme hizmeti lisansı sorunu azalır, ama konteyner koordinasyonunun hukuki niteliği (acente/NVOCC/komisyoncu) **uzman görüşü gerekli**.

---

## Karar 2 — Ortak konteyner dolmazsa ne olur

**Seçenekler:** (a) kapanış tarihini bir kez uzat (bekletme); (b) kalan payları LCL (parsiyel) tarifesine çevir, fark alıcılara dağıtılır; (c) konteyneri iptal et, kaporaları iade et; (d) boşluğu tedarikçi/platform doldurur (tedarikçi kendi stoğunu ekler).

**Kaynaklı olgu:** LCL konsolidatörlerinin çoğunda minimum B/L ücreti 1 veya 2 CBM'e denk gelir, 0,3 CBM yük 1 CBM'den faturalanır: https://gofreight.com/glossary/lcl-less-than-container-load ; ölçü sapmasında yük yeniden fiyatlanabilir: https://marketplacelearn.walmart.com/guides/walmart-cross-border-imports-less-than-container-load-lcl-shipments ; sabit konsolidasyon takvimi olan işletmelerde kaçırma (rolled) olasılığı düşük: https://www.dhl.com/content/dam/dhl/global/dhl-global-forwarding/documents/pdf/dhl-glo-dgf-ocean-connect-lcl-brochure-23april2019.pdf. Konsolidatörlerin "doluluk hedefi tutmazsa" ne yaptığı, iptal ücreti ve kapora oranı için kaynak **bulunamadı [doğrulanamadı]**; bu kısım forwarder sözleşmesine bağlı.

**Öneri [öneri]:** Kademeli kural: kapanıştan 14 gün önce doluluk eşiği (ör. %60) tutmuyorsa alıcıya üç seçenek sun: bir kez en çok 14 gün bekle / LCL fiyatıyla (m³ başına yeni tarife önceden gösterilir) devam / ücretsiz iptal. Otomatik LCL'ye çevirme yapma; alıcı açık onayı olsun. Konteyner açılırken LCL yedek tarifesi forwarder'dan yazılı alınsın. **Güven: orta.**

**Gerekçe:** Alıcı payı m³ bazlı olduğundan LCL'ye dönüşte birim maliyet yükselir; sürpriz fark güveni bozar. Seçenekleri alıcıya bırakmak platformun fiyat taahhüdü vermemesini sağlar.

---

## Karar 3 — Konteyner payı iptal kuralı

**Seçenekler:** (a) kapanışa kadar ücretsiz iptal; (b) kapora bir kademeli kayıp (kapanıştan 14 gün önce %0, 14-7 gün %50, sonrası %100); (c) kapanıştan sonra iptal yok, ancak payı başka alıcıya devredebilir.

**Kaynak:** Tipik kapora oranı/cayma kuralları için kaynak bulunamadı [doğrulanamadı]. **Öneri [öneri]:** (b)+(c): kapora platformda değil, alıcı-tedarikçi/forwarder arasında dekontla kaydedilir; pay devri izni (aynı m³, onaylı alıcıya) sunulur. Kapora tutarı için ilk forwarder sözleşmesinden alt sınır alınmalı. **Güven: düşük-orta.** Hukuki geçerlilik (haksız şart, Venezuela/Türkiye tüketici dışı ticari sözleşme) **uzman görüşü gerekli**.

---

## Karar 4 — Kısmi ödemeyle üretime geçiş

**Seçenekler:** (a) üretim için tam peşin; (b) kısmi avans (ör. %30) + kalan yükleme öncesi/BL kopyası karşılığı; (c) akreditif/belge karşılığı; (d) açık hesap (kapsam dışı).

**Kaynaklı olgu:** Ticaret Bakanlığı Venezuela sunumu (31-10-2024) alıcı ülkeyle ilgili olarak peşin ödemeden olabildiğince kaçınılmasını, para transferi sorunlarını ve BL olmadan malın gümrükten çekilebildiğini uyarıyor (projedeki araştırma notundan aktarıldı; PDF bu turda yeniden okunamadı): https://ticaret.gov.tr/data/63db6fcd13b876d06090b575/Venezuela_Ulke_Sunumu_31_10_2024.pdf. Akreditif: Venezuela bağlantılı akreditifler için bankaların isteksizliği 2017 tarihli ICC haberleri ve başka eski kaynaklarda anılıyor [eski]; 2026'da Kolombiya'nın Bancóldex'i Venezuela bankalarıyla akreditif pilotu ve onaylama hattı hazırlıyor (Mayıs 2026): https://www.valoraanalitik.com/?p=609274 ve https://www.mincit.gov.co/prensa/noticias/comercio/mincit-y-bancoldex-mejor-financiamiento-venezuela — Türk bankalarının benzer bir hat sunduğu **doğrulanamadı**.

**Öneri:** (b). Tedarikçi üretimi yalnız kendi hesabında avansın "onaylandı" kaydından sonra başlatır; sipariş durumları mevcut akışla (payment_reported → payment_confirmed → in_production) zaten uyumlu. Avans oranını teklifte tedarikçi belirler, platform %30'un altı için "yüksek tedarikçi riski" notu gösterir. Kalan ödeme için "BL/yükleme belgesi karşılığı" şablon seçeneği sun. **Güven: orta.**

**Gerekçe:** Ödeme platformda olmadığı için platformun elinde tek koz kayıt ve belge adımlarıdır; avans-kayıt-onay-başlat sırası tedarikçiyi korurken alıcıya belge yükleme/BL kanıtı hakkı verir.

---

## Karar 5 — Doğrulama ölçütü

**Piyasa:** Alibaba Verified Supplier'da üçüncü taraf denetim şirketinin yerinde incelemesi (işletme belgesi, tesis, kalite süreci, Ar-Ge) ve herkese açık değerlendirme raporu var; ayrıntılı ölçüt listesi yayımlanmıyor: https://seller.alibaba.com/verified-supplier ve https://seller.alibaba.com/businessblogs/px001z0dr-what-is-a-verified-supplier-on-alibabacom ; Gold Supplier'da yalnız işletme belgesi doğrulaması olduğu bilgisi üçüncü taraf bloglardan (ikincil): https://casrai.org/guides/alibaba-verified-supplier.

**Türkiye'de çevrim içi doğrulama kaynakları:** Ticaret Sicil Gazetesi sorgusu e-Devlet ve ticaret.gov.tr'de [ikincil özet; menü adlarını canlıda teyit edin]: https://ticaret.gov.tr/ic-ticaret/ticaret-sicili/merkezi-sicil-kayit-sistemi-mersis ; MERSİS sorgusu ünvan/vergi no/sicil no ile; İTO ticaret unvanı için MERSİS ve Gazete teyidini şart koşuyor: https://ito.org.tr/documents/Ticaret-Sicil/onemli_bilgiler_ve_duyurular/unvan_hatirlatma.pdf ; TİM e-Devlet'te "Üyelik Belgesi Sorgulama/Doğrulama" hizmetleri: https://www.turkiye.gov.tr/turkiye-ihracatcilar-meclisi ve haber: https://www.birgun.net/haber/85-bin-ihracatci-uyelik-bilgilerini-e-devlet-ten-sorgulayabilecek-280580 (2019 tarihli, güncel durum teyit edilmeli). Vergi levhasının karekod/belge numarasıyla doğrulanabildiği bir blogda geçiyor ama üçüncü kişilerin girişsiz doğrulayıp doğrulayamayacağı **doğrulanamadı**: https://lemonacademy.co.uk/vergi-levhasi-ve-ticaret-sicil-sorgulama-guncel-rehber (düşük otorite).

**Öneri [öneri] — asgari uygulanabilir süreç (2 kademe):**
- Kademe 1 "Kayıtlı" (admin elle, ~15 dk): vergi levhası (karekod/VKN kontrol), ticaret sicil gazetesi/MERSİS eşleşmesi (ünvan, kuruluş tarihi, imza yetkilisi), TİM/ihracatçı birliği üyelik belgesi doğrulaması (e-Devlet kodu), şirket e-posta alan adı + web sitesi eşleşmesi, banka hesap sahibi adı = ünvan, yaptırım listesi taraması (OFAC SDN, AB listesi).
- Kademe 2 "Doğrulanmış" (rozet): Kademe 1 + görüntülü fabrika/depo turu (tarihli ekran görüntüsü/video kaydı) + 1-2 referans/ihracat faturası; yerinde veya üçüncü taraf denetim raporu yüklenirse ayrı "denetlenmiş" etiketi.
Rozet metni neyin doğrulandığını ve tarihini göstersin; yıllık yenileme. **Güven: orta-yüksek** (ölçütler yaygın uygulama; resmî sayfa kullanılabilirliği teyide muhtaç).

---

## Karar 6 — Marka adı

**"Trato":** İspanyolca "anlaşma / muamele" anlamı (BRIEF'te belirtildi; sözlük kaynağı bu turda doğrulanmadı). Türkçe'de anlamı olmadığını varsaymak [doğrulanamadı]. Genel arama düzeyinde çakışmalar: aynı adlı indirim/alışveriş uygulaması (App Store, Türkiye mağazası dahil): https://apps.apple.com/tr/app/trato/id1457897864?l=tr ; Nikaragua için al-sat pazaryeri "Trato Nicaragua": https://apps.apple.com/ni/app/trato-app/id1624819101?l=en ; Brezilya C2C pazaryeri "Nosso Trato" (2016, komisyon modelli): https://gust.com/companies/nosso-trato ; sözleşme/satın alma yazılımı olarak "Trato": https://www.cbinsights.com/company/trato/financials. **Bu marka tescil araştırması değildir**; USPTO/TÜRKPATENT/SAPI (Venezuela)/EUIPO taraması ve alan adı/sosyal medya kontrolü ayrıca gerekli (**uzman görüşü gerekli**).

**Alternatifler (genel arama; çakışma kontrolü sınırlı):**

| Ad | Çağrışım / telaffuz | Bulgu |
|---|---|---|
| Zarpe | "zarpar" = limandan yola çıkış; ES kolay, TR "zarpe" okunur | "Zarpes" adlı bir deniz izni uygulaması (Meksika App Store) var: https://apps.apple.com/mx/app/zarpes/id6745921888; tam ad lojistik girişimi bulunamadı |
| Bósforo | Boğaz = koridorun Türk ucu; TR "Bosforo" okunur | "Bosforas" adlı B2B e-ticaret uygulaması (Türkiye'de çalışıyor) dahil birkaç benzer ad: https://apps.apple.com/ke/app/bosforas/id6470183765 — **orta çakışma** |
| Medcaribe | Akdeniz+Karayip | Tam ad bulunamadı; "Medcare Shipping" benzer: https://es.panjiva.com/scac_profiles/profile/MEDP (düşük) |
| Venturk | Venezuela+Türk | Tam ad bulunamadı; "Ventur" seyahat markaları var (düşük-orta) |
| Turvex | Türk+ihracat | Tam ad bulunamadı (sonuçlarda yalnız genel ticaret haberleri) |
| Puertomar | Liman+deniz, ES doğal, TR telaffuz kolay | Ekvador'da aynı adlı aktif gıda ticaret şirketi (Puertomar S.A.): https://www.veritradecorp.com/en/ecuador/imports-and-exports-puertomar-sa/ruc-1391799101001 — **yüksek çakışma** |
| Cargamar | Yük+deniz | Sonuçlarda bulunamadı; ES'de genel kelime birleşimi, çakışma olasılığı yüksek olabilir (yetersiz arama) |
| Ancla | Çıpa, ES; TR "ancla" okunur ama anlamsız | Aramada bulunamadı; çok genel kelime, marka tescili güç olabilir |
| TurVen | Türk+Venezuela | **Kaçının:** "Turkven Services C.A." adlı Venezuelalı firma kaydı var: https://panjiva.com/Turkven-Services-C-A/92645330 |
| Bahía / Mersina / Anatolia Link vb. | — | Bu turda aranmadı |

**Öneri:** Çalışma adı olarak Trato kalabilir; kalıcı ad için Zarpe veya Medcaribe'yi (tam çakışma bulunamadı) önce tescil/alan adı taramasına sok. Güven: **düşük** (yalnız yüzeysel arama).

---

## Karar 7 (STATUS'ta yok, ama etkili): Navlun vekil değeri makul mü?

- Kaynaklı veriler: 40HQ Tianjin→Puerto Cabello 4.132 USD (09-12-2025, MSC, 45 gün) ve 40HC Guangzhou/Shenzhen→La Guaira 10.442-11.722 USD, 34-42 gün (Flexport, geçerlilik 08-09-2026), Qingdao/Tianjin→Puerto Cabello 10.300-10.400 USD (Eki-Kas 2026) — projedeki araştırma notundan; kaynak: https://goodhopefreight.com/venezuela/2026-freight.html , https://www.flexport.com/rates/guangzhou-guangdong_province-china/la_guaira-venezuela. Bu turda Goodhope sayfası yeniden açılamadı (zaman aşımı).
- Küresel Drewry WCI kompozit: 4.032 USD/40ft (26-11-2026); 4.176 (19-11-2026): https://www.freshplaza.com/north-america/article/9894855/global-container-freight-rates-fall-3-to-us-4-176/ (aktarma). Xeneta: Uzak Doğu→Akdeniz ortalama spot 5.114 USD/FEU (26-11-2026), Aralık başında Akdeniz'e spot +%17,2: https://www.ajot.com/news/xeneta-weekly-ocean-container-shipping-market-update-december-4-2026 [ikincil, özet].
- Türkiye çıkışlı Mersin/İstanbul→Karayip kuzey kıyısı 40ft fiyatı için kaynaklı değer **bulunamadı [doğrulanamadı]**. Transit: Aliağa→La Guaira ~34g 8s, 2 aktarma; Puerto Cabello→Mersin ~26g 19s (Fluent Cargo; platform tahmini, ters yön): https://www.fluentcargo.com/routes/turkey/venezuela ; https://www.fluentcargo.com/routes/venezuela/turkey. Aktarma noktaları (Kingston, Curaçao, Cartagena, Colón) önceki araştırma notundan; hat bazında doğrulanamadı.
- **Karar:** 7.300 USD, Çin→Venezuela 2026 fiyatlarının altında ve global ortalamanın üstünde; Akdeniz çıkışı ve aktarma kısıtı düşünüldüğünde makul bir orta değer ama kaynaklı değil. Güven: düşük. Hesaplayıcıda aralık (ör. 5.000-10.500) göstermek ve gerçek forwarder teklifiyle değiştirmek önerilir. Hiç doğrudan hizmet olmadığı için zamanlama 30-40 gün + liman/gümrük gecikmeleri varsayılmalı.

---

## Ödeme gerçekliği ve uyarılar (Karar 4 ve platform davranışı için dayanak)

- **OFAC:** GL 57 (14-04-2026) BCV ve Banco de Venezuela, Banco del Tesoro, Banco Digital de los Trabajadores ile finansal hizmetleri kısmen yetkilendiriyor; engellenmiş varlıkları serbest bırakmaz, SDN taraması gerekir: https://diazreus.com/wp-content/uploads/2026/04/OFAC-ALERT-GL57-ENG.pdf (projedeki araştırma notundan). 27-08-2026'da GL 46D/47B/48C/50C/51C/52B/54B/61A yayımlandı; 28-09-2026 listesinde GL 48D ve 49B var, tam metin okunamadı: https://ofac.treasury.gov/recent-actions/20260827 , https://ofac.treasury.gov/recent-actions/20260928 .
- **EO 13884:** "Venezuela Hükümeti" tanımı PDVSA ve merkez bankası dahil tüm devlet kurumlarını kapsıyor; ABD ile bağı olmayan şirketler de maddi destek nedeniyle ikincil yaptırıma maruz kalabilir (takdire bağlı); gıda/ilaç gibi insani ürünler istisna: https://www.dechert.com/knowledge/onpoint/2019/8/us-imposes-blocking-sanctions-on-government-of-venezuela--signal.html (2019 tarihli, güncel durum OFAC'tan teyit edilmeli).
- **AB:** Rejim 69 kişiye uygulanıyor; son uzatma 10-01-2027'ye kadar (Council sayfası, son gözden geçirme 29-06-2026): https://www.consilium.europa.eu/en/policies/venezuela ; 2017/2063 sayılı Tüzük silah ve iç baskıda kullanılabilecek malzeme ambargosu içerir (Ek II listesi okunamadı): https://eur-lex.europa.eu/eli/reg/2017/2063. Türkiye AB üyesi olmadığı için doğrudan bağlayıcılığı **uzman görüşü gerekli** (Türk bankalarının uyumu ayrı konu).
- **Döviz/banka:** Bazı devlet bankaları aylık 1.000 USD limit uyguluyor (haber özeti): https://www.criptonoticias.com/mercados/llegaron-dolares-efectivo-venezuela-acceso-limitado/ ; resmî-paralel kur farkı Eylül 2026 sonunda yılın en düşük seviyesinde, BCV Temmuz'da farkı ~%15'te sabitledi (Holland & Knight raporu özeti; PDF okunamadı): https://www.hklaw.com/-/media/files/insights/publications/2026/10/venezuela-update/102026_es_arca.pdf ; BCV resmî kuru Haziran'da ~612 Bs/USD (Infobae): https://www.infobae.com/venezuela/2026/06/22/no-basta-con-mas-dolares-reclaman-reformas-estructurales-para-lograr-estabilidad-cambiaria-en-venezuela/ . Döviz kontrolünün resmî olarak kalktığına dair kaynak **bulunamadı**; bir ekonomist kontrolün kaldırılması için fark <%20 şartını öne sürüyor (Bloomberg Línea): https://www.bloomberglinea.com/latinoamerica/venezuela/las-proyecciones-para-el-dolar-oficial-del-bcv-en-venezuela-durante-julio-de-2026/ — durum **doğrulanamadı**.
- **USDT:** UCV akademisyeni (Mart 2026) şirketlerin 3-4 aylık ödemeleri USDT ile yaptığını, bir muhabir bankanın Venezuela'ya ödemeyi reddettiğini anlatıyor: https://www.criptonoticias.com/comunidad/adopcion/importar-exportar-venezuela-usdt-competitividad/ (3 Nis 2026; kripto medyası, taraflı olabilir). Binance P2P devlet bankalarını açtı: https://eldiario.com/2026/04/15/binance-habilito-bancos-publicos-venezuela-p2p/ . Zelle için güncel kaynak bulunamadı [doğrulanamadı].
- **Platform davranışı [öneri]:** (1) ödeme ekranında "Platform ödemeyi tutmaz; banka havalesi reddedilebilir; USDT kullanıyorsanız ağ/adres doğrulayın" uyarısı; (2) alıcının/tedarikçinin SDN/kamu bağlantısı beyanı (checkbox + tarih); (3) sipariş kalemlerinde hassas mal beyanı (silah, gözetim/izleme ekipmanı, çift kullanımlı, yaptırımlı alan); (4) kamu kuruluşuna satış varsa uyarı ve elle inceleme; (5) tutar eşiğinde ek belge. Hukuken bağlayıcı olup olmadığı **uzman görüşü gerekli**.

## Rekabet tablosu

| Kanal | Venezuela'ya özgü ne sunuyor | Sunmayan | Ücret modeli | Kaynak |
|---|---|---|---|---|
| Alibaba.com | İspanyolca arayüz; Trade Assurance (kullanılabilirliği Venezuela için genel olarak doğrulanamadı) | Landed cost, ortak konteyner, Venezuela'ya özgü ödeme | Satıcı üyelik + yaklaşık %2-3 TA ücreti [ikincil, değişken] | https://www.chilat.com/h5/al-por-mayor/comprar-en-alibaba-desde-venezuela ; https://activity.alibaba.com/ggs/trade_assurance.html |
| Made-in-China | Alıcıya ücretsiz; ücretli listeleme paketleri | Veri yok | Listeleme paketi [fiyat doğrulanamadı] | https://www.shopify.com/enterprise/blog/largest-b2b-marketplaces |
| TurkishExporter | İspanyolca RFQ sayfaları, Venezuela kategorileri | Landed cost, konsolidasyon, ödeme | Üyelik kademeleri (Premium ~8.000 USD, şüpheli) | https://www.turkishexporter.com.tr/es/rfq/exportar-importar/venezuela/ ; https://www.turkishexporter.com.tr/tr/membership-package/ |
| TradeKey, diğer Türk portalları, BtoBturk | Bu turda Venezuela özgü bilgi bulunamadı | — | Doğrulanamadı | https://www.g2.com/es/sellers/btobturk |
| Çin satın alma ajansları (örn. Chilat) | İspanyolca WhatsApp desteği, konsolidasyon, kurye/hava/deniz | Türkiye koridoru yok | Hizmet bedeli [doğrulanamadı] | https://www.chilat.com/h5/al-por-mayor/comprar-en-alibaba-desde-venezuela |
| Puerta a puerta kargo | ABD/Panama/Çin→Venezuela, aileler arası paylaşım; ticari ithalat gevşek uygulama (Temmuz 2025'ten itibaren sıkılaştı) | Fatura/menşe/COMEX uyumu zayıf, B2B toplu mal | Hacme/kg göre [fiyat bulunamadı] | https://finanzasdigital.com/asocav-puerta-a-puerta-octubre-2025/ ; https://www.prensa.com/SERVICIO_DE_COURIER-VENEZUELA-ESCASEZ-DESABASTECIMIENTO_0_4573042695.html |
| Colón Serbest Bölge | Venezuela, Zona Libre reexportlarında 2. büyük varış (ilk iki ayda 141,7 M USD) | Türk üretici doğrudan erişimi, landed cost | Serbest bölge tüccar marjı [doğrulanamadı] | https://www.infobae.com/panama/2026/06/21/nearshoring-venezuela-y-carga-mas-dinamica-las-claves-detras-del-repunte-de-la-zona-libre-de-colon-en-2026/ |
| WhatsApp/Instagram aracıları | Hacmi ve ölçeği hakkında kaynak bulunamadı | — | — | [doğrulanamadı] |
| Fuarlar ve TİM B2B programları | Caracas'ta "Hecho en Turquía" (Kas 2025 duyurulmuş; sonraki edisyon doğrulanamadı) | Süreklilik, maliyet hesabı | Katılım ücreti | https://tim.org.tr/en/venezuela-export-products-fair-and-b2b-program-commences-under-the-auspices |

## Hangi kategorilerle açılmalı

- Talep kanıtı: 2023'te makarna 91,4 M, un 89,0 M USD (OEC/Bakanlık): https://oec.world/profile/bilateral-country/tur/partner/ven ; 2025 COMTRADE dağılımı yukarıda. Makarna Mart 2025'ten beri %40 AEC (önceki araştırma notu) ve gıda/kozmetik alıcıda Registro Sanitario gerektiriyor (önceki araştırma notu §2.1) — sürtünme yüksek.
- Düşük mevzuat sürtünmesi: tekstil/giyim/mobilya genelde rejim kodu yok (önceki araştırma notu §2.1); TurkishExporter'daki Venezuela RFQ'ları PVC pencere, tesisat, giyim kategorilerinde yoğun görünüyor (dizin sayfaları; hacim doğrulanamadı): https://www.turkishexporter.com.tr/es/rfq/exportar-importar/venezuela/ .
- **Öneri [öneri]:** İki raylı açılış: (1) sürtünmesi düşük ürünler (tekstil, mobilya, yapı/tesisat, plastik ev eşyası, temizlik/kâğıt) ve (2) alıcının zaten sağlık kaydı olduğu paketli gıda/temizlik; ilk konteyner için yük karması (karışık m³) düşünülmeli. **Güven: orta-düşük.**

## Doğrulanamayanlar

1. Türkiye çıkışlı 20'/40'HC navlun fiyatları (Mersin/İstanbul→La Guaira/Puerto Cabello) ve hat bazında aktarma limanları.
2. Konsolidatörlerin doluluk hedefi tutmayınca uygulamaları, iptal/cayma kuralları ve tipik kapora oranları.
3. Alibaba Gold/Verified güncel yıllık ücretleri; Made-in-China, TradeKey ücretleri; TurkishExporter Premium fiyatı (sayfa şüpheli).
4. Venezuela'da Alibaba/Trade Assurance'ın genel kullanılabilirliği; Zelle'nin B2B kullanım yaygınlığı; WhatsApp/Instagram aracılarının hacmi.
5. Döviz kontrolünün güncel hukuki durumu (resmen kalkmış mı, yarı serbest mi); Türk bankalarının Venezuela havalesi kabul edip etmediği.
6. Vergi levhasının üçüncü kişilerce girişsiz doğrulanıp doğrulanamayacağı; e-Devlet/TİM hizmetlerinin 2026 kullanılabilirliği.
7. Türkiye→Venezuela ihracatının TÜİK/GTİP bazında 2025 dökümü (yalnız COMTRADE kategorileri bulundu); makarna 2025 tutarı.
8. Marka: gerçek tescil durumu; "trato" kelimesinin Türkçe çağrışımı.
9. OFAC GL 48D/49B ve 2026 AB gözden geçirme metinlerinin ayrıntısı.

## Uzman görüşü gerekli

- Yaptırım uyumu: Türk ihracatçı/platform için OFAC ikincil yaptırım riski, AB rejiminin Türk firmaya uygulanışı, SDN ve kamu bağlantısı tarama yükümlülüğü, ödeme havalesinde Türk bankası uyumu.
- Platformun hukuki niteliği: konteyner koordinasyonu (NVOCC/acente/komisyoncu), ödeme kaydı tutmanın ödeme hizmeti sayılıp sayılmadığı, kripto ödeme kaydı.
- İptal/kapora şartlarının geçerliliği ve iki ülke hukukunda uygulanabilirliği.
- Marka tescil taraması (TÜRKPATENT, SAPI, USPTO, EUIPO) ve alan adı.
- Venezuela ithalat mevzuatı güncellemeleri (Decreto 5.198 vb.), gümrük komisyoncusu zorunluluğu ve COMEX kayıtları.
- Doğrulama kayıtlarının KVKK/veri koruma uyumu (vergi levhası, imza sirküleri saklama).
