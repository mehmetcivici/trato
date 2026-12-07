# Venezuela ithalat araştırması (Trato)

Araştırma tarihi: 2026-12-05. Her satırda kaynak ve kaynağın tarihi var. "Doğrulanamadı" = bulunamadı ya da kaynaklar çelişiyor. "Tahmin" = kaynaksız çıkarım. Eşlik eden dosyalar: `duty_rates.json`, `freight.json`.

**Genel uyarı.** Bu belge bağlayıcı değildir. Bağlayıcı tarife ve gümrük işlemi için Venezuela'da yetkili gümrük komisyoncusu (agente aduanal) gerekir; Ticaret Bakanlığı sunumuna göre gümrük işlemlerini yalnız yetkili komisyoncu yapabilir.

---

## 1. Gümrük vergisi (Arancel de Aduanas)

### 1.1 Yasal çerçeve ve yöntem

- Güncel tarife: **Decreto N° 4.944** (24-04-2024), Gaceta Oficial 6.804 Ext. (25-04-2024). HS 2022 tabanlı, 10 haneli. Sütun 3 = AEC (Arancel Externo Común) ad valorem oranı; sütun 4 = "Ex.AEC" istisna oranı (E harfi, AEC'nin yerine **öncelikle** uygulanır); sütun 5 = import rejimi (izin/kayıt kodları). Kaynak (tam metin PDF, 376 sayfa): https://www.traviesoevans.com/travieso/wp-content/uploads/gacetas/2024/04-abril/2024-04-25-6804-extraordinario.pdf (24-04-2024).
- **Decreto N° 5.103** (06-03-2025, GO 6.890 Ext.) tarifeyi kısmen değiştirdi: Ex.AEC sütununda ~580 alt kalem (ilaç sektörü için 0, süt ürünleri/şeker/pirinç/makarna/bazı kuruyemişler için 20-40 vb.), BK/BIT muafiyetini Comité de Comercio Exterior (COMEX) yönetimine taşıdı, bazı rejim kodlarını değiştirdi. Kaynak: https://traviesoevans.com/travieso/wp-content/uploads/gacetas/2025/03-marzo/2025-03-06-6890-extraordinario.pdf (06-03-2025).
- **Decreto N° 5.198** (31-12-2025, GO 6.952 Ext., yürürlük 05-01-2026): 1.371 alt kalemi ve iki teknik eki değiştiriyor; 753 alt kalem "preferente e inmediata" (Ex.AEC) uygulamasına giriyor (et/sakatat, balık, sebze özü/suyu, kamış şekeri, petrol yağları, döşemelik ürünler örnek verilmiş), 636 alt kalemde rejim değişikliği var; yerli sanayiyi koruyan yönde. Kaynak (Baker McKenzie, Ocak 2026): https://www.bakermckenzie.com/en/insight/publications/2026/01/venezuela-new-partial-amendment-to-the-customs-tariff-schedule. İkincil kaynak (tek kaynak): bir "dışlanmış" 58 alt kalemin %26 Ex.AEC'ye geçtiği bildiriliyor (Acceso a la Justicia). **Kararnamenin tam metni/ekleri bulunamadı; bu nedenle `duty_rates.json` 5.198 değişikliklerini içermiyor (doğrulanamadı). Yüzlerce gıda alt kalemi etkilenmiş olabilir.**
- 2026 içinde alıkoyma/başka tarife oranı değişikliği bulunamadı (Temmuz 2026 Decreto 5.376 yalnız ihracat yasağı rejimi ekliyor; Acceso a la Justicia, 06-07-2026).

**Nasıl hesaplandı.** 6.804 PDF'inden 11.875 on haneli satır ayrıştırıldı, Ex.AEC (E) varsa o, yoksa AEC alındı; 5.103'ün Ex.AEC tabloları üstüne yazıldı. Fasıl bazında ortanca (`ad_valorem_pct`), p10-p90 (`range`) ve min-maks (`min_max`) JSON'da. "A" (havacılık, 0%) işaretleri uygulanmadı (maddesi 12: araç çıkana kadar yürürlükte değil). Ayrıştırma otomatik; satırların ~%2'si orada ilk aşamada oran bulamadı ve elle doğrulanmadı. **İlk yerleştirmede fasıl değil, mümkünse 4-6 haneli alt kalem oranı kullanılmalı** (aşağıdaki örneklere bakın).

### 1.2 Oran kademeleri

- Tarife 0-40 arası dağılıyor; sık görülen kademeler: 0, 2, 4, 6, 8, 10, 12, 14, 15, 16, 18, 20, 24, 26, 30, 35, 40 (6.804 + 6.890 verisinden sayıldı). Tek bir 57 oran var (2525.10, muhtemelen özel).
- Ortalama gümrük vergisi %13,8 (T.C. Ticaret Bakanlığı Venezuela Ülke Sunumu, 31-10-2024: https://ticaret.gov.tr/data/63db6fcd13b876d06090b575/Venezuela_Ulke_Sunumu_31_10_2024.pdf).
- PwC genel özeti %5-35 diyor, sermaye malı %5, ara mal %10-15, mamul %15-35 (PwC Worldwide Tax Summaries, son gözden geçirme 30-09-2026: https://taxsummaries.pwc.com/venezuela/corporate/other-taxes). **Bu özet tarife verisiyle tam örtüşmüyor** (sermaye malında çok sayıda 14 ve 0 var); tarifenin kendisini esas aldım.
- **BK / BIT** (sermaye malı / bilişim-telekom) işaretli kalemler: nominal AEC yazıyor ama COMEX "Certificado de Exoneración" ile **0%** uygulanabilir (Decreto 4.944 md. 8-9; 5.103 ile COMEX'e devredildi). Uygulama alıcıya bağlı ve belge gerektirir.

### 1.3 İstenen fasıllar için özet

Tüm değerler yüzde. Ayrıntı ve alt kalem notları `duty_rates.json` içinde. Güven: yüksek yok; en iyi "medium", çünkü 5.198 uygulanamadı.

| Fasıl | Tipik | p10-p90 | Güven | Dikkat çeken alt kalemler |
|---|---|---|---|---|
| 04 süt | 20 | 8-20 | low | süt tozu 0403.90 ve peynir 0406: 40 (5.103) |
| 07 sebze | 10 | 0-10 | medium | |
| 09 kahve/baharat | 10 | 10-15 | medium | çay 0902: 30 |
| 10 tahıl | 8 | 0-40 | low | pirinç 1006: 40; buğday/mısır 0-2 |
| 11 un/değirmen | 20 | 2-20 | medium | un 1101: 20 |
| 15 yağlar | 10 | 6-20 | low | soya/ayçiçeği 1507/1512: çoğunlukla 20; 1509: 10 |
| 17 şeker | 20 | 2-40 | low | 1701: 40 (5.103) |
| 18 kakao | 24 | 15-24 | medium | çikolata 1806: 24 |
| 19 un mamulleri | 20 | 16-40 | low | **makarna 1902: 40 (5.103; önceki 20)**; bisküvi/gofret 1905: 20 |
| 20 konserve | 14 | 14-20 | medium | |
| 21 çeşitli gıda | 16 | 2-30 | low | 2103: çoğunlukla 20, 4 kalem 40 |
| 22 içecek | 20 | 20-40 | low | 2202.10 ve bazı alt kalemler 40 |
| 25 tuz/taş/çimento | 4 | 4-4 | medium | |
| 32 boya | 12 | 2-14 | medium | |
| 33 kozmetik | 18 | 12-18 | medium | 3303-3307: 18 |
| 34 sabun/deterjan | 14 | 2-35 | medium | çok dağınık |
| 39 plastik | 14 | 2-18 | medium | hammadde 2; 3923/3924/3926: 18 |
| 40 kauçuk | 14 | 4-16 | medium | lastik 4011: 6-30 karışık |
| 48 kağıt | 14 | 2-16 | medium | |
| 52 pamuk | 18 | 10-26 | medium | |
| 54 sentetik filament | 18 | 2-26 | medium | |
| 55 sentetik elyaf | 18 | 2-26 | medium | |
| 57 halı | 35 | 35 | medium | |
| 61 örme giyim | 35 | 12-35 | low | 81 kalem AEC 35, 53 kalem Ex.AEC 12 |
| 62 dokuma giyim | 12 | 12-35 | low | 63 kalem Ex.AEC 12, 46 kalem 35 |
| 63 ev tekstili | 35 | 35 | medium | |
| 64 ayakkabı | 22 | 2-35 | medium | |
| 68 taş mamulleri | 12 | 6-15 | medium | |
| 69 seramik | 10 | 2-20 | medium | 6911: 20 |
| 70 cam | 14 | 4-30 | medium | 7013: 18; 7010: 30 |
| 72 demir-çelik | 12 | 2-14 | medium | |
| 73 çelik eşya | 14 | 12-18 | medium | |
| 74 bakır | 12 | 4-14 | medium | |
| 76 alüminyum | 12 | 2-16 | medium | |
| 82 el aleti/çatal-bıçak | 18 | 16-18 | medium | |
| 83 çeşitli metal | 16 | 16-16 | medium | |
| 84 makine | 14 | 0-16 | medium | 187 kalem 0 (çoğu BK) |
| 85 elektrik | 16 | 0-18 | low | 103 kalem 0 (BIT/Ex.AEC) |
| 87 taşıt/parça | 18 | 14-20 | medium | 8703/8704: 20 (bazı 8703: 40) |
| 90 optik/medikal | 14 | 0-18 | low | 9018: 0/14/16 |
| 94 mobilya | 18 | 16-18 | medium | |
| 96 çeşitli | 18 | 16-18 | medium | |

### 1.4 Muafiyetler (landed cost'u en çok oynatabilecek şey)

- Başkanlık kararnameleri ile belirli alt kalemlerde **gümrük vergisi ve IVA muafiyeti** periyodik olarak uzatılıyor. Decreto 5.104 (06-03-2025, GO 6.890): Ek I'deki alt kalemlere **%90 gümrük vergisi ve %90 IVA** muafiyeti ("de pleno derecho", hem kamu hem özel ithalatçılar); Ek II-IV bazı bakanlıklara %100. Ticaret Bakanlığı sunumu (31-10-2024) önceki dönem için 1.550 koda %90 + 441 koda tam muafiyet diyor. Güncel durum: Decreto 5.207 (Ocak 2026) "IVA, impuesto de importación ve tasa por determinación del régimen aduanero" muafiyeti getiriyor (PwC Venezuela, Ocak 2026; PDF 403 verdi, **kapsamı/süresi doğrulanamadı**). 2025 için Decreto 5.071 (GO 6.869 Ext., 27-12-2024) 1.568 kalemde %90 + 456 kalemde %100 muafiyet (Acceso a la Justicia). 2026 sonrası liste ve geçerlilik tarihi **doğrulanamadı**.
- Ürün önerisi: `duty_rates` tablosuna "muaf olabilir" notu eklemek; kesin hesapta muafiyet listesini (Ek I) ayrıca yüklemek gerekir. Liste Decreto 5.104 PDF'inde (yukarıdaki GO 6.890) var.
- IVA muafiyeti sermaye malı ve bilişim için **kaldırıldı** (Decreto 5.103 ile birlikte yayınlanan düzenleme, KPMG/Acceso a la Justicia özetleri; ayrıntı doğrulanamadı).

### 1.5 Türkiye–Venezuela Ticaretin Geliştirilmesi Anlaşması

- İmza 17-05-2018, yürürlük **21-08-2020** (WIPO / T.C. Ticaret Bakanlığı: https://trade.gov.tr/free-trade-agreements/venezuela, sayfa tarihi 11-02-2022). Menşe kuralları Ek III; tercihli çizelgeler Ek I (I-A Türkiye, I-B Venezuela); hariç tutulan ürünler Ek II (II-A Türkiye, II-B Venezuela).
- **Çelişki:** trade.gov.tr "yürürlüğe girişte sanayi ve tarım ürünlerinde gümrük vergisi sıfırlanır, sınırlı dışlama listesi hariç" diyor. Ticaret Bakanlığı Venezuela sunumu (31-10-2024) ise ticarete konu ürünlerin %92'sini kapsadığını, bazılarında vergi anında sıfırlandığını, bazılarında **3, 5, 7 yılda kademeli** sıfırlandığını söylüyor. Ürün bazında hangi kalemin hangi takvimde olduğu **doğrulanamadı** (ek PDF'ler okunamadı).
- Tercihin işlemesi: menşe ispatı (menşe belgesi) gerekir; 6.804 tarifesinde tercih sütunu yok, yani tercihli oran tarife sütunlarının **üstünde ayrı** uygulanır. İşleyiş ayrıntıları (belge adı, uygulama yöntemi) **doğrulanamadı**. Trato hesabında şimdilik tercih uygulamayın; en fazla "tercih olabilir, vergiyi azaltabilir" notu düşün.
- Not: Temmuz 2023'te yatırım koruma anlaşması imzalandı (Bakanlık sunumu); Ağustos 2026'da ikinci bir anlaşma haberi var (The Logistics World, doğrulanamadı).

---

## 2. Diğer ithalat masrafları

| Kalem | Değer | Kaynak / durum |
|---|---|---|
| IVA (genel) | **%16** | PwC Tax Summaries (30-09-2026); Ticaret Bakanlığı sunumu (31-10-2024) "KDV %16". Yasa aralığı %8-16,5; genel oran %16 |
| IVA tabanı | gümrük kıymeti **+ gümrük vergisi + diğer tahakkuklar** (yani IVA vergi üstüne de binar) | Decreto 5.104 md. 2 (GO 6.890, 06-03-2025), IVA Kanunu md. 21, 27'ye atıfla |
| Gümrük vergisi tabanı | CIF değeri (IVA hariç) | PwC (30-09-2026) |
| "Tasa por servicio de aduana" | **%1** — doğru adı **"Tasa por Determinación del Régimen Aduanero"**, gümrük kıymetinin %1'i, beyanname tescilinde doğar | Decreto 1.505 "Reglamento de las Tasas Aduaneras" (eski, 1999 tarihli yasa dayanağı); 2021 ikincil yorum "halen %1". Güncel resmi metin **doğrulanamadı**. Muafiyet kararnamelerinde ayrıca sayılıyor (Decreto 4.619/2021, 5.207/2026) |
| Gümrük depolama | kıymetin %1-5'i, gümrük antrepo/sahasında bekleyen mallara | Ley Orgánica de Aduanas (WIPO): https://www.wipo.int/wipolex/edocs/lexdocs/laws/es/ve/ve046es.pdf. Zorunlu masraf değil, geç çekme maliyeti |
| IGTF (yabancı para işlem vergisi) | **%3**; yabancı para/kripto ile yapılan bazı ödemelerde; yerel kullanım 15-07-2024'ten beri 0 olan alanlar var | PwC (30-09-2026); Bakanlık sunumu (31-10-2024) "yabancı para ile ödemeye %3 ek vergi". İthalatçı USD ile tedarikçiye ödeme yaparken geçerli mi **doğrulanamadı**; Trato hesabına koymadım |
| Gümrük komisyoncusu | zorunlu (agente aduanal); işlem ~1 hafta | Ticaret Bakanlığı sunumu (31-10-2024). Komisyoncu ücreti için kaynak **yok** |
| Sigorta | yasal oran yok; sigorta kıymete dahil | Tahmin: CIF hesabı |

**Gümrük kıymeti (CIF) nasıl bulunur.** Venezuela GATT/DTÖ Madde VII (işlem değeri) esasını izler; gümrük kıymeti = mal bedeli + navlun + sigorta (CIF, varış limanına kadar). Resmi dayanak: Ley Orgánica de Aduanas ve PwC (CIF tabanı). Trato formülü bu yüzden: `cif = goods + freight + insurance`; `duty = cif × duty%`; `fee = cif × 1%`; `iva = (cif + duty + fee) × 16%` — IVA tabanının "diğer tahakkukları" kapsadığına ilişkin Decreto 5.104 tanımına göre **hizmet bedeli de tabana girer** (kesin metin: "tributos, recargos... y otros gastos que se causen por la importación"). Mevcut `estimate_landed_cost` formülü bunu tam yapıyor mu kontrol edin (bkz. son bölüm).

### 2.1 Ön izinler / kayıtlar (ürün grubuna göre)

Kaynak: tarifenin sütun 5'i (6.804 + 6.890 ile güncellendi) ve rejim kodlarının anlamı (6.890 md. 4). Sayılar fasıl içinde o koda sahip alt kalem adedidir.

Rejim kodları: 3 = Sağlık Bakanlığı izni; 5 = menşe ülke sağlık sertifikası; 6 = Tarım Bakanlığı sağlık izni; 8 = Gıda Bakanlığı ithalat lisansı; 9 = COMEX izni (eski Dış Ticaret ithalat lisansı); 12 = Sağlık Bakanlığı **sağlık kaydı** (Registro Sanitario, SACS); 13 = Tarım Bakanlığı sağlık kaydı; 14 = Gıda Bakanlığı izni; 20 = **SENCAMER** COVENIN norm kaydı / teknik reglamento kaydı.

| Ürün grubu | Gereken belgeler | Kanıt |
|---|---|---|
| İşlenmiş gıda (19, 20, 21, 22) | Menşe sağlık sertifikası (5) + **Registro Sanitario** (12) | Fasıl 19: 31/31 kalem 5+12; fasıl 20: 82/82; fasıl 22: 37/37 kalem 5, 32 kalem 12; fasıl 21: 52 kalem 12 |
| Süt/yağ/şeker (04, 15, 17) | 5 + 12; bazılarında Gıda lisansı (8) ve COMEX (9) | Fasıl 04: 81 kalem 5, 61 kalem 12, 55 kalem 8; fasıl 17: 15 kalem 3 (Sağlık izni), 10 kalem 9 |
| Hububat/sebze/baharat (07, 09, 10, 11) | 5 + 6 (Tarım sağlık izni) | Fasıl 07: 101/101 kalem 5, 88 kalem 6; fasıl 10: 54/54 kalem 5+6; pirinç/mısır için 5.103 ile COMEX (9) eklendi |
| Kozmetik/kişisel bakım (33) | **Registro Sanitario** (SACS) | Fasıl 33: 30/62 kalem rejim 12; sunum: kozmetik ürün kaydı zorunlu |
| İlaç/medikal (30, 90) | Registro Sanitario/İzin; 3004 için **COMEX RL 3** | Decreto 5.198: bazı ilaçlar için RL 12 yerine RL 3 (INHRR → SACS izni → COMEX), PwC Ocak 2026: https://www.pwc.com/ve/es/assets/documentos/stl/NAL-COMEX-RL-3-Decreto-5198-20250119.pdf. Fasıl 90: 28 kalem 12, 22 kalem 15 |
| Plastik, lastik, metal, makine, taşıt (39, 40, 72, 73, 84, 85, 87) | Bazı kalemlerde **SENCAMER** (20) | Fasıl 87: 136/261 kalem; 84: 37; 85: 33 (+17 elektrik izni); 40: 33; 39: 7 |
| Tekstil/giyim/mobilya (52-63, 94) | Genelde rejim kodu **yok** | Fasıl 54, 55, 57, 94: 0; fasıl 61: 3; 62: 1 |

Kurumsal notlar (T.C. Ticaret Bakanlığı Venezuela sunumu, 31-10-2024): ambalajlı/işlenmiş ürünün **marka kaydı SAPI**'de yapılmalı; ilaç, gıda, kozmetik ürün kaydı zorunlu (COVENIN/ISO/IQNet kabul); hayvansal/tarımsal ürünlerde **INSAI** sağlık sertifikası; işlenmiş gıda ve içecekte nihai izin Gıda Bakanlığı'ndan; SACS'a ürün kaydı **ithalatçı** yaptırır. Süreç uzun ve maliyetli (sunum). SACS Temmuz 2026 genelgesi (DGSACS-008/2026) ithalatçılara aynı gereklilikleri hatırlatıyor (yalnız özet görüldü; doğrulanamadı: https://logcluster.org/en/documents/venezuela-circular-del-servicio-autonomo-de-contraloria-sanitaria-ministerio-de-salud-9).

Kozmetik için ithalatçıdan istenenler (üçüncü taraf özeti, resmi kopya değil): firma kaydı, vigente sağlık işletme lisansı, sağlık sorumlusu, üreticiyle temsil sözleşmesi, üretici yetki belgesi.

---

## 3. Navlun, transit ve ticaret hacmi

### 3.1 Navlun

- **Türkiye çıkışlı konteyner navlunu için herkese açık, tarihli ve kaynaklı bir fiyat bulunamadı** (Flexport, iContainers, Cogoport, Hapag-Lloyd, Fluent Cargo, çoklu arama; yalnız Çin/ABD çıkışlı teklifler var). Bu nedenle `freight.json` değerleri **vekil (proxy) aralıklarıdır**, `confidence: low`; üretimde kullanmadan önce en az bir forwarder / hat teklifi alın.
- Vekil veriler (hepsi Çin çıkışlı, limana liman):
  - 40HQ Tianjin → Puerto Cabello: **4.132 USD** (9 Ara 2025, MSC, 45 gün, Busan aktarma) — https://goodhopefreight.com/venezuela/2026-freight.html
  - 20GP/40GP/40HQ Çin → La Guaira: 9.000 / 9.350 / 9.350 USD (29 Haz 2026, MSC, 32-40 gün)
  - 40HQ Qingdao/Tianjin → Puerto Cabello: **10.300-10.400 USD** (14 Eki - 10 Kas 2026); Maracaibo için aynı fiyat (CMA, 21 Eki 2026)
  - 40HC Guangzhou/Shenzhen → La Guaira: 10.442-11.722 USD, 34-42 gün (Flexport, 08-09-2026 geçerli): https://www.flexport.com/rates/guangzhou-guangdong_province-china/la_guaira-venezuela
  - Yorum: 2025 sonundan 2026 sonuna Venezuela rotasında fiyat ~2,5 kat artmış görünüyor (aynı kaynağın iki ucu). Akdeniz çıkışı daha kısa olsa da aktarmalı olduğu için çok farklı olacağını varsaymak **tahmin**; `usd_low/usd_high` bu yüzden geniş (40HC 4.100-10.500).
- Avrupa → Venezuela: 18-30 gün FCL (interwf.com, 04-10-2026: https://interwf.com/blog/shipping-to-venezuela/), fiyat tablosu yok.
- **Transit (Türkiye ↔ Venezuela):** doğrudan hizmet yok; en az 2 aktarma. Puerto Cabello → Mersin/Dardanel hızlı rota 26-34 gün (Fluent Cargo'nun iki farklı sayfa değeri: 26g19s ve 34g3s), Puerto Cabello → Tekirdağ 39g9s, 2 aktarma, 1-4 haftada bir hizmet (Hapag-Lloyd HLCU; ters yön, tarih belirtilmemiş; sorgu tarihi 26-30 Kas 2026): https://www.fluentcargo.com/routes/venezuela/turkey. Planlamada ~**33 gün** kullandım (tahmin: ters yön verisi orta noktası). Karayip aktarma noktaları: Kingston, Curaçao, Cartagena, Kolon (CMA CGM "Veneziola" besleyici: Kingston-Curaçao-La Guaira-Puerto Cabello-Cartagena; tarihsiz).
- Bu rotada çalışan hatlar: MSC (Puerto Cabello + La Guaira), Maersk (Puerto Cabello, La Guaira, Maracaibo, Guanta, Guaranao), CMA CGM, Hapag-Lloyd (Mersin tarafında). Hat bazında Türkiye bağlantısı **doğrulanamadı**. MSC: https://www.msc.com/tr/local-information/america/venezuela ; Maersk: https://maersk.com/tr-tr/local-information/venezuela.
- Mersin'de Kasım 2026 yoğunluk (kapasite ~%90, 20 güne varan gecikme) haberi var ama Körfez yüklerine ilişkin; Venezuela'ya etkisi **doğrulanamadı** (seavantage.com, 24-11-2026).

### 3.2 İkili ticaret (resmi)

T.C. Ticaret Bakanlığı Venezuela Ülke Sunumu (31-10-2024; veri TÜİK): İhracat / ithalat (milyon USD): 2019: 132 / 20; 2020: 236 / 62; 2021: 299 / 551; 2022: 366 / 717; **2023: 365 / 367**; 2024 Oca-Eyl: 249 / 298 (−%8,3 ihracat). TİM Şubat 2025 notu (ikincil aktarım): 2024 ihracat 306,9 / ithalat 357,7 milyon USD; Habertürk 2024 ihracat 293 milyon (kaynaklar arası fark, **kesinleşmedi**). Bakan Bolat 665 milyon USD toplam hacim ve 3 milyar hedef (yıl belirsiz).

**2023 başlıca ihracat kalemleri (GTİP, USD):** makarna 190219: 91,4 milyon; un 110100: 89,0 milyon; madeni yağ 271019: 32,7 milyon; konserve (16.02.32): 19,0 milyon; soya yağı 150710: 14,6 milyon; hijyenik havlu/bebek bezi 961900: 10,8 milyon; temizlik maddeleri 340111: 9,2 milyon; çikolata 210690: 6,7 milyon; kıymetli metal 711319: 5,7 milyon; waffle/gofret 190532: 4,4 milyon. Başlıca sektörler: gıda, kozmetik/temizlik, gübre, otomotiv (lastik/akü/yağ), tekstil, ilaç. Venezuela'nın dünyadan 2023 ithalatı: elektrikli makine (85) 1,26 milyar; makine (84) 1,12 milyar; taşıt (87) 845 milyon; hububat (10) 756 milyon; plastik (39) 514 milyon.

**Trato için önemli:** makarna (en büyük ihracat kalemi) **40%** AEC/Ex.AEC ile Mart 2025'ten beri çok daha pahalı olabilir; un 20, soya yağı 20.

---

## 4. Limanlar (UN/LOCODE)

Kontrol: UN/LOCODE listesinin GitHub aynası (datasets/un-locode, UNECE verisi): https://raw.githubusercontent.com/datasets/un-locode/main/data/code-list.csv. **Yedi kodun hepsi geçerli ve deniz limanı işlevli.** Yanlış kod yok. Venezuela limanlarında listede koordinat boş olduğu için onlar yaklaşık (genel bilgi, kaynaksız) değerlerdir.

| Kod | Ad | Enlem | Boylam | Koordinat kaynağı |
|---|---|---|---|---|
| TRMER | Mersin | 36.717 | 34.633 | UN/LOCODE (3643N 03438E) |
| TRIST | İstanbul | 41.017 | 28.967 | UN/LOCODE (4101N 02858E) |
| TRIZM | İzmir | 38.417 | 27.150 | UN/LOCODE (3825N 02709E) |
| VELAG | La Guaira | 10.60 | -66.93 | yaklaşık |
| VEPBL | Puerto Cabello | 10.47 | -68.01 | yaklaşık |
| VEMAR | Maracaibo | 10.63 | -71.64 | yaklaşık (3. taraf: 10.6315, -71.642) |
| VEGUT | Guanta | 10.24 | -64.60 | yaklaşık |

Notlar:
- **Ambarlı** konteyner terminali ayrı koda sahip: **TRAMR** (İstanbul, 4058N 02842E); listede ayrıca TRAMB ve TRPAM adlı başka "Ambarli" satırları var. Projede "İstanbul/Ambarlı" TRIST olarak tutuluyorsa makul; ama navlun/ETA dili Ambarlı ise TRAMR'ye geçmeyi düşünün. "TRIST"te koordinat Ambarlı'dan ~25 km uzak (hesapta sorun değil).
- **Aliağa** (TRALI) ayrı kod; projede yok. Bir tarama sonucu "VELAG = Maracaibo" yazıyordu; bu bir 3. taraf hatasıdır, resmi liste VELAG = La Guaira.

---

## 5. Kur (BCV, anahtarsız)

- **Önerilen:** `https://ve.dolarapi.com/v1/dolares/oficial` — anahtar yok, CORS `*`, 100.000 istek/gün limiti (başlık `ratelimit-limit`). Kullanım sırasında (05-12-2026) döndü:
  ```json
  {"moneda":"USD","fuente":"oficial","nombre":"Dólar","compra":null,"venta":null,"promedio":935.4819,"fechaActualizacion":"2026-12-04T00:00:00-04:00"}
  ```
  Bkz. https://dolarapi.com/docs/venezuela/. Diğer uç noktalar: `/v1/dolares` (oficial + paralelo), `/v1/cotizaciones` (USD+EUR), `/v1/historicos/dolares/oficial` (2023'ten günlük), `/v1/estado`. `promedio` alanı kullanılacak; `compra/venta` boş.
- **Doğrulama:** BCV ana sayfası (https://www.bcv.org.ve/, `-k` ile; sertifika zinciri sorunlu) aynı gün **USD 936,3518**, "Fecha Valor: 07 Aralık 2026" gösteriyor. dolarapi 04-12 (Cuma) değerini veriyor (935,4819); BCV bir sonraki iş günü için kuru önceden yayımlıyor. İkisi tutarlı; **fark ~%0,1, kaynak olarak dolarapi'nin BCV'yi izlediği resmen belgelenmemiş** (sayfada kaynak yazmıyor). Güncellenme sıklığı: BCV iş günü başına bir kez; dolarapi'nin kendi sıklığı belgelenmemiş (`fechaActualizacion` günlük 00:00 -04:00).
- Paralel kur aynı yanıtta (1.080,67 Bs, 04-12-2026): resmi ile **~%15,5 fark** var. Trato "BCV resmi" gösteriyor; ithalatçılar fiilen paralel kura yakın işlem yapabilir; ekranda uyarı düşünülmeli.
- Yedek: BCV sayfasını doğrudan ayrıştırmak (HTML `id="dolar"` bloğunda "USD 936,35…") ama kırılgan; pydolarve.org o an yanıt vermedi.
- `fx_rates.source` alanına 'BCV' yazın ve `fetched_at` yanında BCV'nin `fecha valor` tarihini de saklamanız faydalı olur (yarına geçerli değer yayımlanıyor).

---

## 6. Ödeme alışkanlıkları

- Bankacılık: bankalar küresel sistemden büyük ölçüde kopuk; muhabir bankalar Venezuela bağlantılı havaleleri sıkı inceliyor/reddediyor. Ticaret Bakanlığı (31-10-2024): "para transferi yapılamaması, ödemelerin başka ülkeler üzerinden yapılması, nakit ödeme, **kripto (USDT)**" güncel sorunlar arasında; "yükleme öncesi ödemeden olabildiğince kaçının" ve "BL olmadan gümrükten ürün çekilebiliyor" uyarısı var.
- USDT: ithalatçıların fiilen yaygın kullandığı yol (CriptoNoticias, 03-04-2026: https://www.criptonoticias.com/comunidad/adopcion/importar-exportar-venezuela-usdt-competitividad/; bir ihracatçının alıcı bankası Venezuela'ya ödemeyi bloke etmiş, USDT ile ödenmiş). Kripto medyası kaynak; **taraflı olabilir**.
- Zelle: ABD banka hesabı gerektirdiği için sınırlı (CriptoNoticias, tarihsiz/2026 öncesi görünüyor; ikincil).
- **Yaptırımlarda değişiklik:** OFAC **Genel Lisans 57** (14-04-2026) BCV, Banco de Venezuela, Banco del Tesoro, Banco Digital de los Trabajadores ve %50+ bağlı kuruluşlarla finansal hizmetleri yetkilendiriyor; engellenmiş varlıkları serbest bırakmıyor, SDN taraması şart (King & Spalding, Diaz Reus uyarısı; Baker McKenzie, Cleary): https://diazreus.com/wp-content/uploads/2026/04/OFAC-ALERT-GL57-ENG.pdf. GL 56 hükümetle koşullu ticari müzakereye izin veriyor. Bu, ödeme koridorlarını açabilir; Türk bankalarının fiilen havale kabul edip etmediği **doğrulanamadı**.
- Nakit USD ve USDT ile Binance P2P: Banco de Venezuela Binance'e eklendi (CriptoNoticias, 15-04-2026). Günlük perakende Pago Móvil (bolívar) yaygın; B2B ithalat ödemesi için kaynak **yok**.
- Dolarizasyon %60-65'e geriledi (Bakanlık sunumu, 2024); IGTF %3 yabancı para ödemesi için (yukarıda).
- Trato'nun "platform dışı ödeme" tasarımı (Zelle/USDT/havale/nakit) bu çıktılarla örtüşüyor; **USDT'yi birinci sınıf seçenek yapmak** ve "Türk bankası havaleyi reddedebilir" uyarısı göstermek yerinde.

---

## 7. Güven düzeyi düşük kalanlar

1. Decreto 5.198 (Ocak 2026) oranları: metin bulunamadı; gıda fasılları etkilenmiş olabilir.
2. Türkiye çıkışlı navlun fiyatı: kaynaklı değer yok (vekil).
3. TDA tercihli oran takvimi ve belge usulü.
4. 2026 muafiyet kararnamesi (5.207) kapsamı ve süresi.
5. Tasa %1'in güncel resmi metni.
6. IGTF'nin ithalat ödemesine uygulanıp uygulanmadığı.
7. Gümrük komisyoncusu, liman/terminal ücretleri (THC, demuraj) için kaynaklı değer bulunamadı; Trato hesabında bu kalemler yok, ithalatçı sonradan öder.

---

## Güncelleme — 6 Ara 2026

Amaç: Decreto 5.198 ve muafiyet/tercih bilgisini doğrulamak. **Sonuç: `duty_rates.json` ve `seed_rates.sql` DEĞİŞTİRİLMEDİ** (betik yeniden çalıştırıldı, diff boş). Gerekçe: hiçbir fasıl/GTİP oranı için orta+ güvenle yeni değer bulunamadı; kararname ekleri (oran tabloları) resmî metinden okunamadı. Güven: yüksek = resmî metin görüldü; orta = iki bağımsız ikincil; düşük = tek ikincil. Bu turda **hiçbir resmî Gaceta metni okunamadı** (traviesoevans zaman aşımı; tradex.com.ve çözümlenemedi), bu yüzden "yüksek" yalnız Resmî Gazete (TR) için geçerli.

### (a) Decreto 5.198 — var; oranlar doğrulanamadı
- Var: Decreto 5.198, 31-12-2025, GO 6.952 Ext., yürürlük 05-01-2026; 4.944 tarifesini kısmen değiştirir; 1.371 alt kalem + 2 teknik ek; 753 alt kalem "preferente e inmediata" (Ex.AEC) uygulamasına giriyor, 636 alt kalemde rejim değişikliği; Rejim 9 = "COMEX izni"; sermaye/BIT malında IVA muafiyeti COMEX Ex.AEC muafiyet sertifikasıyla birlikte kullanılabilir; ilaçta 180 günlük geçici izin; Rejim 9/11/20 için 30 gün uyum süresi (03-02-2026'ya kadar). Kaynak: Baker McKenzie, Ocak 2026 (https://www.bakermckenzie.com/en/insight/publications/2026/01/venezuela-new-partial-amendment-to-the-customs-tariff-schedule) + PwC Venezuela notu Ocak 2026 (https://www.pwc.com/ve/es/assets/documentos/stl/NAL-COMEX-RL-3-Decreto-5198-20250119.pdf; yalnız arama özeti, PDF 403) + Acceso a la Justicia. Güven: **orta** (varlık/tarih/kapsam).
- Baker McKenzie yazısı **hiçbir oran/yüzde vermiyor**; oranlar yalnız eklerde. Ek içeriği doğrulanamadı → hiçbir GTİP oranı değiştirilmedi.
- Acceso a la Justicia: "dışlanmış" 58 alt kalem md. 3 ile %26 ad valorem (AEC istisnası) ve md. 22 ile Decreto 5.146 (30-06-2025) yürürlükten kalkıyor. Güven: **düşük** (tek kaynak; 58 kalemin hangileri olduğu bilinmiyor; muafiyet dışlaması mı tarife oranı mı belirsiz). Uygulanmadı.
- Not: 5.198'in tarife oranlarını fasıl ortancasını değiştirecek ölçüde etkileyip etkilemediği bilinmiyor. Gıda fasılları (02, 03, 15, 17 vb.) için 753 Ex.AEC kalemi riski sürüyor.

### (b) Başka güncel tarife düzenlemesi
- 5.198 sonrası oran değiştiren genel bir kararname bulunamadı. Gördüklerim: Decreto 5.376 (GO 43.409, 06-07-2026) 126 alt kalemde ihracat yasağı rejimi (ithalatı ilgilendirmez; Acceso a la Justicia, tek kaynak); GO 43.442 (21-08-2026) listesinde 4.944 md. 37 sütun 4'ü (Ex.AEC) değiştiren bir **resolución** adı geçiyor (yalnız vLex dizin satırı, içerik görülmedi; **doğrulanamadı**, oranı bilinmiyor). Güven: düşük; uygulanmadı.

### (c) %1 harç ve %16 IVA
- IVA genel oranı **%16**: PwC Tax Summaries (son gözden geçirme 30-09-2026) + vLex/hukuk analizi "md. 63 sabit %16" → **orta**. Nisan 2026'da dolaşan "%25'e çıkıyor (1 Mayıs 2026)" haberi **sahte**: SENIAT 30-04-2026'da yalanladı (Prensa Latina https://www.prensa-latina.cu/?p=1738686 ; La Patilla https://lapatilla.com/2026/04/30/el-chavismo-incrementara-el-iva-a-25-lo-que-revelo-el-seniat-en-sus-redes/) → orta. Kripto ödemelerde "%8-16,5 / +25" haberi (CriptoNoticias) ithalat IVA'sına ilişkin değil; doğrulanamadı.
- **Tasa por Determinación del Régimen Aduanero %1**: 2026 için doğrulayan metin **bulunamadı**. Değişim kanıtı da yok. Decreto 5.207 (aşağıda) ayrı vergi kalemi olarak sayıyor, yani tasa hâlâ var. Güven: düşük-orta; değer olduğu gibi bırakıldı.
- IVA tabanı ve formül: değişiklik kanıtı yok.

### Muafiyetler (hesaba katılmıyor; durum netleşti)
- **Önceki notta düzeltme:** Decreto 5.207 (GO 42.292/43.292, 09-01-2026; 12-01-2026'dan itibaren 1 yıl) **yalnız akaryakıt türevleri ve benzin katkı/girdileri** için IVA + ithalat vergisi + tasa muafiyetidir. Genel ürünlerle ilgisi yok. Kaynaklar: Baker McKenzie Alerta Legal Ocak 2026, Lega Abogados, KPMG Síntesis Legal 01-2026, PwC, Finanzas Digital → **orta/yüksek**.
- **Decreto 5.196** (31-12-2025, GO 6.952 Ext., 31-12-2026'ya kadar): IVA Yasası md. 17/1 ithalat muafiyetini (temel gıda: pirinç, un, **makarna**, şeker, kahve, süt, margarin, **yemeklik yağ**; gübre; **ilaç**; kitap/gazete; mısır/soya vb.) **askıya alır**; yerine, Ek I'deki GTİP kodları için COMEX "Certificado de Exoneración" ile IVA muafiyeti koyar (Ek I kod sayısı kaynaklara göre 1.351/1.445 çelişkili). Karar 5.145 (30-06-2025) yürürlükten kalktı. Kaynak: Grant Thornton Venezuela Nota informativa 2026-01 (okunan PDF, metni aktarıyor: https://www.grantthornton.com.ve/globalassets/1.-member-firms/venezuela/2026/ni-resumen-decreto-de-suspension-de-exenciones-del-iva.pdf) + Cachicamo blog özeti + Acceso a la Justicia (önceki 5.145 için aynı mekanizma, 02-10-2025) → **orta**. Etki: makarna/un/yağ gibi başlıca Türk ihraç kalemlerinde IVA %16 uygulanır (muafiyet ancak Ek I + COMEX sertifikasıyla); Trato'nun mevcut formülü (her zaman %16) bu yüzden **doğru/temkinli**.
- **Decreto 5.197** (31-12-2025, 31-12-2026'ya kadar): Ek I kodlarında **%90 ithalat vergisi + %90 IVA** muafiyeti (kamu ve özel); Ek II-IV ve CSC için %100 (belirli bakanlıklar). Kaynak: TTPN hukuk bülteni (tek kaynak, ayrıntılı) + öncül 5.146 yapısı Acceso a la Justicia'da aynı → **düşük-orta**. Ek I'in GTİP listesi görülemedi, tasa harcının kapsanıp kapsanmadığı doğrulanamadı. Bu nedenle hiçbir ürünün vergisi düşürülmedi.
- JSON'a muafiyet alanı **eklenmedi** (liste olmadan alan anlamsız); gen betiği değiştirilmedi. Gelecekte: `exempt_prefixes` benzeri bir tablo için Ek I kod listesi alınmalı.

### (d) Türkiye–Venezuela anlaşması
- Yürürlükte: Ticaretin Geliştirilmesi Anlaşması, imza 17-05-2018, Türkiye RG 01-06-2020 (31142 Mük.), **yürürlük 21-08-2020**. Kaynak: T.C. Ticaret Bakanlığı (https://ticaret.gov.tr/dis-iliskiler/serbest-ticaret-anlasmalari/yururlukte-bulunan-stalar/venezuela, sayfa tarihi 12-11-2021) → **yüksek** (resmî site).
- Kapsam: Venezuela tarife satırlarının %91,7'sinde vergiyi en geç 7 yılda sıfırlar (İMMİB duyurusu, Ticaret Bakanlığı yazısına atıfla: https://immib.org.tr/TR/duyuru-haberler-turkiyevenezuela-ticaretin-gelistirilmesi-anlasmasi) → **orta** (Bakanlık sunumunda "%92" ile uyumlu). Taviz örnekleri: tavuk, süt tozu, peynir altı suyu, kuru meyve, bitkisel yağlar, şekerleme, **un, makarna**, domates salçası (İMMİB). **Ürün bazlı yıllık takvim doğrulanamadı** (Ek I-B okunamadı); dolayısıyla "bugün 2026'da makarna için vergi kaç" bilinmiyor.
- Menşe: 6-9-2020 RG 31236 yönetmeliği (https://www.resmigazete.gov.tr/eskiler/2020/09/20200906-2.htm): kanıt belgesi **EUR.1** (ihracatçı doldurur, gümrük idaresi onaylar, 12 ay geçerli), ikili kümülasyon (Venezuela girdisi Türk menşeli sayılır). → **yüksek** (resmî metin). Ürün bazlı menşe kriterleri (Ek III) doğrulanamadı.
- Karar: tercih hesaba katılmıyor (oran takvimi yok). Ürün notu "EUR.1 ile vergi düşebilir" olarak kalmalı.

### Doğrulanamayanlar
1. 5.198 ek tablolarındaki GTİP oranları; "58 alt kalem %26" ayrıntısı.
2. 21-08-2026 GO 43.442'deki Ex.AEC resolución içeriği.
3. 5.196 Ek I ve 5.197 Ek I GTİP listeleri (kod sayısı çelişkili) ve COMEX sertifikası pratikte alınabiliyor mu.
4. %1 tasa'nın 2026 metni; 5.197'nin tasayı kapsayıp kapsamadığı.
5. TDA ürün bazlı indirim takvimi ve menşe kriterleri.
6. Resmî Gaceta metinleri doğrudan okunamadı; tüm 2026 bilgileri ikincil kaynaklıdır.
