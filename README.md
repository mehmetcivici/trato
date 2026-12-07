# Trato

Türk tedarikçileri Venezuelalı alıcılarla buluşturan B2B pazar yeri prototipi. "Trato" çalışma adıdır.

Canlı demo: https://trato-omega-dun.vercel.app

Öne çıkanlar:

- **İndirilmiş maliyet:** her üründe FOB fiyatının yanında, seçilen Venezuela limanına tahmini birim maliyet
  (navlun + sigorta + GTİP'e göre gümrük vergisi + gümrük hizmet bedeli + IVA), USD ve BCV kuruyla Bs.
- **Çevirili mesajlaşma:** alıcı İspanyolca, tedarikçi Türkçe yazar; mesaj karşı tarafın dilinde de saklanır.
- **Sohbet içinde teklif → sipariş:** teklif kartı, kabul, sipariş çizelgesi, ödeme kaydı (ödeme platform dışında).
- **Teklif talebi panosu**, tedarikçi doğrulama, numune isteği, düşük bant genişliği için çevrimdışı mesaj kuyruğu.

Gönderimi platform düzenlemez; alıcı ve tedarikçi kendi aralarında ayarlar. Navlun yalnız tahmindir.

## Yapı

| Klasör | İçerik |
|---|---|
| `supabase/` | Postgres şeması, RLS, RPC'ler (migration'lar), pgTAP testleri |
| `web/` | Next.js 16 web arayüzü (es / tr / en) |
| `app/` | Flutter uygulaması (Android, iOS, macOS, Windows) |
| `seed/` | Örnek katalog, ürün fotoğrafları ve atıfları (`CREDITS.md`), yükleyici |
| `content/` | Yardım rehberleri (üç dilde) |
| `docs/` | `BRIEF.md` (ürün ve tasarım sözleşmesi), `STATUS.md` (durum), araştırma ve inceleme raporları |

## Yerelde çalıştırma

Gerekenler: Docker (ya da OrbStack), [Supabase CLI](https://supabase.com/docs/guides/cli), Node 22+; uygulama için Flutter 3.47+.

```sh
supabase start                       # yerel Supabase (API 59321)
(cd seed && npm install)
tool/check.sh                        # veritabanını kurar, testleri koşar, örnek kataloğu yükler

cd web
cp .env.example .env.local           # anahtarlar: supabase status -o json
npm install
PORT=3100 npm run dev                # http://localhost:3100/es
```

Uygulama: `cd app && tool/run_local.sh -d macos`.

Yerel demo hesapları `tool/check.sh` ile oluşur (alıcı, tedarikçi, admin); ayrıntı `docs/STATUS.md` içinde.
Bu hesaplar ve şifreleri yalnız yerel geliştirme içindir. Yükleyici, yerel olmayan bir veritabanına
`SEED_PASSWORD` verilmeden yükleme yapmaz.

## Testler

```sh
tool/check.sh                                    # pgTAP + tohum + tip denetimi
cd web && npm test && npm run typecheck          # birim testleri
npm run build && npx next start -p 3100          # ardından: node scripts/e2e.mjs (ve diğer e2e betikleri)
cd app && flutter test                           # birim, widget, golden
```

## Fotoğraflar

Ürün fotoğrafları Pixabay, Unsplash ve Wikimedia Commons kaynaklıdır; her görselin yazarı, lisansı ve kaynağı
`seed/CREDITS.md` içinde ve sitedeki krediler sayfasında listelenir. Fotoğraflar kendi lisanslarına tabidir.
