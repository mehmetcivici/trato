// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class L10nTr extends L10n {
  L10nTr([String locale = 'tr']) : super(locale);

  @override
  String get navMarket => 'Pazar';

  @override
  String get navRfqs => 'Talepler';

  @override
  String get navMessages => 'Mesajlar';

  @override
  String get navOrders => 'Siparişler';

  @override
  String get navAccount => 'Hesap';

  @override
  String get searchHint => 'Ürün, tedarikçi veya GTİP kodu ara';

  @override
  String get searchHintShort => 'Ürün ara';

  @override
  String get searchClear => 'Aramayı temizle';

  @override
  String get destPortLabel => 'Varış';

  @override
  String get destPortTitle => 'Varış limanı';

  @override
  String fxLine(String rate) {
    return 'BCV $rate Bs/USD';
  }

  @override
  String fxUpdated(String date) {
    return 'BCV resmi kuru, $date';
  }

  @override
  String get categoriesTitle => 'Kategoriler';

  @override
  String get categoriesAll => 'Tümü';

  @override
  String get recentRfqsTitle => 'Son talepler';

  @override
  String get seeAll => 'Tümünü gör';

  @override
  String get productsTitle => 'Ürünler';

  @override
  String productsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count ürün', one: '1 ürün');
    return '$_temp0';
  }

  @override
  String get sortLabel => 'Sırala';

  @override
  String get sortRelevance => 'İlgi';

  @override
  String get sortLanded => 'En düşük teslim maliyeti';

  @override
  String get sortPrice => 'En düşük FOB fiyatı';

  @override
  String get sortNewest => 'En yeni';

  @override
  String noResultsTitle(String query) {
    return '«$query» için sonuç yok';
  }

  @override
  String get noResultsBody =>
      'Başka bir terim deneyin ya da talep yayınlayıp tedarikçilerin teklif vermesini bekleyin.';

  @override
  String get postRfqCta => 'Talep yayınla';

  @override
  String get filterVerified => 'Yalnız doğrulanmış tedarikçiler';

  @override
  String landedTag(String port) {
    return '$port teslim';
  }

  @override
  String fobAt(String port) {
    return 'FOB $port';
  }

  @override
  String perUnit(String unit) {
    return '$unit başına';
  }

  @override
  String moqLine(String qty) {
    return 'En az $qty';
  }

  @override
  String days(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count gün', one: '1 gün');
    return '$_temp0';
  }

  @override
  String daysShort(int count) {
    return '$count g';
  }

  @override
  String get estimated => 'tahmini';

  @override
  String unitOne(String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'pcs': 'adet',
      'box': 'koli',
      'm2': 'm²',
      'm': 'm',
      'kg': 'kg',
      'ton': 'ton',
      'set': 'takım',
      'other': '$unit',
    });
    return '$_temp0';
  }

  @override
  String unitMany(String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'pcs': 'adet',
      'box': 'koli',
      'm2': 'm²',
      'm': 'm',
      'kg': 'kg',
      'ton': 'ton',
      'set': 'takım',
      'other': '$unit',
    });
    return '$_temp0';
  }

  @override
  String get tiersTitle => 'Miktara göre FOB fiyatı';

  @override
  String get tierColQty => 'Miktar';

  @override
  String tierColPrice(String unit) {
    return 'USD / $unit';
  }

  @override
  String tierFrom(String qty) {
    return '$qty ve üzeri';
  }

  @override
  String get tierCurrent => 'sizin miktarınız';

  @override
  String get calcTitle => 'Venezuela\'ya indirilmiş maliyet';

  @override
  String get calcQty => 'Miktar';

  @override
  String get calcPort => 'Varış limanı';

  @override
  String calcBelowMoq(String qty) {
    return 'En az sipariş $qty.';
  }

  @override
  String get bdGoods => 'FOB mal bedeli';

  @override
  String bdGoodsDetail(String qty, String price) {
    return '$qty × $price';
  }

  @override
  String get bdFreight => 'Deniz navlunu';

  @override
  String bdFreightLcl(String cbm) {
    return 'Parsiyel yükte $cbm (LCL)';
  }

  @override
  String bdFreightFcl(int count) {
    return '$count × tam 40HC';
  }

  @override
  String get bdInsurance => 'Sigorta';

  @override
  String get bdCif => 'CIF değeri';

  @override
  String get bdDuty => 'Gümrük vergisi';

  @override
  String bdDutyDetail(String pct, String chapter) {
    return '$pct · fasıl $chapter';
  }

  @override
  String get bdCustomsFee => 'Gümrük rejimi belirleme ücreti (TDRA)';

  @override
  String get bdIva => 'KDV (IVA)';

  @override
  String bdTotal(String port) {
    return '$port teslim toplam';
  }

  @override
  String bdPerUnit(String unit) {
    return '$unit başına';
  }

  @override
  String bdInBs(String rate) {
    return 'Bolivar karşılığı, BCV kuru $rate';
  }

  @override
  String bdCartons(String cartons, String cbm) {
    return '$cartons koli · $cbm';
  }

  @override
  String get bdNote => 'Tahminidir, bağlayıcı değildir. Gümrük müşaviri, iç nakliye ve depolama dahil değildir.';

  @override
  String get packagingTitle => 'Ambalaj ve lojistik';

  @override
  String get unitsPerCarton => 'Koli içi adet';

  @override
  String get cartonCbm => 'Koli hacmi';

  @override
  String get cartonKg => 'Koli ağırlığı';

  @override
  String get cartonsPer40hc => '40HC\'ye sığan koli';

  @override
  String get hsCode => 'GTİP kodu';

  @override
  String get fobPortLabel => 'Yükleme limanı';

  @override
  String get leadTime => 'Üretim süresi';

  @override
  String get sample => 'Numune';

  @override
  String get sampleYes => 'Var';

  @override
  String get sampleNo => 'Yok';

  @override
  String get specsTitle => 'Özellikler';

  @override
  String get descriptionTitle => 'Açıklama';

  @override
  String get contactSupplier => 'Tedarikçiyle iletişim';

  @override
  String get shareWhatsapp => 'WhatsApp ile paylaş';

  @override
  String shareProductText(String title, String fob, String landed, String port, String url) {
    return '$title\nFOB $fob · ≈ $landed $port teslim\n$url';
  }

  @override
  String imageCount(int index, int count) {
    return '$index / $count';
  }

  @override
  String get verified => 'Doğrulanmış';

  @override
  String get verificationPending => 'Doğrulanıyor';

  @override
  String get unverified => 'Doğrulanmamış';

  @override
  String respondsIn(String time) {
    return '$time içinde yanıtlar';
  }

  @override
  String exportsSince(String year) {
    return '$year yılından beri ihracat';
  }

  @override
  String employees(String range) {
    return '$range çalışan';
  }

  @override
  String ratingLine(String avg, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count teslim edilmiş sipariş',
      one: '1 teslim edilmiş sipariş',
    );
    return '$avg / 5 · $_temp0';
  }

  @override
  String get noRatings => 'Henüz değerlendirme yok';

  @override
  String get supplierTitle => 'Tedarikçi';

  @override
  String get conversationsEmptyTitle => 'Henüz konuşmanız yok';

  @override
  String get conversationsEmptyBody => 'Bir ürünü açıp «Tedarikçiyle iletişim»e dokunun.';

  @override
  String get pendingTitle => 'Yanıtınızı bekleyenler';

  @override
  String get pendingEmpty => 'Bekleyen bir şey yok. İşlem gerektiren teklif ve siparişler burada görünür.';

  @override
  String composerHint(String mine, String theirs) {
    return '$mine yazın; karşı taraf $theirs okur';
  }

  @override
  String get composerHintShort => 'Mesaj';

  @override
  String get send => 'Gönder';

  @override
  String get sendShortcut => 'Enter gönderir · Shift+Enter yeni satır';

  @override
  String get attach => 'Ekle';

  @override
  String showOriginal(String lang) {
    return 'Orijinali göster ($lang)';
  }

  @override
  String get showTranslation => 'Çeviriyi göster';

  @override
  String translatedFrom(String lang) {
    return '$lang dilinden çevrildi';
  }

  @override
  String translationUnavailable(String lang) {
    return 'Çeviri yok · orijinal $lang';
  }

  @override
  String get translationRetry => 'Çevir';

  @override
  String showAsReceived(String lang) {
    return 'Karşı tarafın gördüğü ($lang)';
  }

  @override
  String langName(String lang) {
    String _temp0 = intl.Intl.selectLogic(lang, {
      'es': 'İspanyolca',
      'tr': 'Türkçe',
      'en': 'İngilizce',
      'other': '$lang',
    });
    return '$_temp0';
  }

  @override
  String get copyText => 'Metni kopyala';

  @override
  String get copied => 'Kopyalandı';

  @override
  String get deliveryQueued => 'Kuyrukta · bağlantı gelince gönderilir';

  @override
  String get deliverySending => 'Gönderiliyor…';

  @override
  String get deliveryFailed => 'Gönderilemedi';

  @override
  String sysQuoteAccepted(String number) {
    return '$number numaralı teklif kabul edildi · sipariş oluştu';
  }

  @override
  String sysQuoteDeclined(String number) {
    return '$number numaralı teklif reddedildi';
  }

  @override
  String sysOrderStatus(String status) {
    return 'Sipariş: $status';
  }

  @override
  String get contextTitle => 'Bağlam';

  @override
  String get contextProduct => 'Sorulan ürün';

  @override
  String get contextQuotes => 'Teklifler';

  @override
  String get contextOrder => 'Devam eden sipariş';

  @override
  String get openContext => 'Bağlamı göster';

  @override
  String get closePane => 'Bölmeyi kapat';

  @override
  String get previewQuote => 'Teklif';

  @override
  String get previewProduct => 'Ürün';

  @override
  String get previewSystem => 'Sipariş güncellemesi';

  @override
  String get previewImage => 'Görsel';

  @override
  String get previewFile => 'Dosya';

  @override
  String get today => 'Bugün';

  @override
  String get yesterday => 'Dün';

  @override
  String unreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count okunmamış', one: '1 okunmamış');
    return '$_temp0';
  }

  @override
  String quoteTitle(String number) {
    return 'Teklif $number';
  }

  @override
  String quoteStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'Bekliyor',
      'accepted': 'Kabul edildi',
      'declined': 'Reddedildi',
      'withdrawn': 'Geri çekildi',
      'expired': 'Süresi doldu',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get colDescription => 'Açıklama';

  @override
  String get colQty => 'Miktar';

  @override
  String get colUnitPrice => 'Fiyat';

  @override
  String get colAmount => 'Tutar';

  @override
  String quoteTotal(String incoterm, String port) {
    return 'Toplam $incoterm $port';
  }

  @override
  String get quoteLead => 'Üretim';

  @override
  String get quoteValid => 'Geçerlilik';

  @override
  String get quotePayment => 'Ödeme';

  @override
  String get quoteVolume => 'Hacim';

  @override
  String get quoteNotes => 'Notlar';

  @override
  String get quoteAccept => 'Teklifi kabul et';

  @override
  String get quoteDecline => 'Reddet';

  @override
  String quoteAcceptTitle(String number) {
    return '$number numaralı teklif kabul edilsin mi?';
  }

  @override
  String quoteAcceptBody(String total, String supplier) {
    return '$supplier ile $total tutarında sipariş oluşturulur. Ödeme platform dışında yapılır ve burada kaydedilir.';
  }

  @override
  String quoteDeclineTitle(String number) {
    return '$number numaralı teklif reddedilsin mi?';
  }

  @override
  String get quoteDeclineBody => 'Tedarikçi reddi görür ve yeni teklif gönderebilir.';

  @override
  String get quoteAccepted => 'Sipariş oluşturuldu';

  @override
  String get viewOrder => 'Siparişi gör';

  @override
  String get confirm => 'Onayla';

  @override
  String get cancel => 'Vazgeç';

  @override
  String get ordersEmptyTitle => 'Henüz sipariş yok';

  @override
  String get ordersEmptyBody => 'Bir teklifi kabul ettiğinizde sipariş ve takibi burada görünür.';

  @override
  String orderStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Onaylandı',
      'proforma_sent': 'Proforma gönderildi',
      'payment_reported': 'Ödeme bildirildi',
      'payment_confirmed': 'Ödeme onaylandı',
      'in_production': 'Üretimde',
      'ready_to_ship': 'Sevke hazır',
      'shipped': 'Yüklendi',
      'in_customs': 'Gümrükte',
      'delivered': 'Teslim edildi',
      'cancelled': 'İptal edildi',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String orderStatusShort(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Onay',
      'proforma_sent': 'Proforma',
      'payment_reported': 'Ödeme bild.',
      'payment_confirmed': 'Ödeme onay',
      'in_production': 'Üretim',
      'ready_to_ship': 'Hazır',
      'shipped': 'Yüklendi',
      'in_customs': 'Gümrük',
      'delivered': 'Teslim',
      'cancelled': 'İptal',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String orderNext(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Tedarikçi proformayı hazırlıyor.',
      'proforma_sent': 'Proformayı inceleyip avans ödemesini bildirin.',
      'payment_reported': 'Tedarikçi ödemenizi kontrol ediyor.',
      'payment_confirmed': 'Ödeme onaylandı. Üretim başlıyor.',
      'in_production': 'Üretimde. Tedarikçi sevke hazır olunca bildirir.',
      'ready_to_ship': 'Hazır. İlk seferle yüklenecek.',
      'shipped': 'Yolda. Malı teslim alınca onaylayın.',
      'in_customs': 'Gümrükte. Teslim alınca onaylayın.',
      'delivered': 'Teslim edildi.',
      'cancelled': 'Sipariş iptal edildi.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String orderPaid(String paid, String total) {
    return '$total tutarın $paid kısmı ödendi';
  }

  @override
  String get orderItems => 'Ürünler';

  @override
  String get orderPayments => 'Ödemeler';

  @override
  String get orderShipping => 'Sevkiyat';

  @override
  String get orderHistory => 'Geçmiş';

  @override
  String get vessel => 'Gemi';

  @override
  String get blNumber => 'Konşimento';

  @override
  String get route => 'Rota';

  @override
  String get reportPayment => 'Ödeme bildir';

  @override
  String paymentMethod(String method) {
    String _temp0 = intl.Intl.selectLogic(method, {
      'zelle': 'Zelle',
      'usdt': 'USDT',
      'wire': 'Havale',
      'cash_usd': 'Nakit USD',
      'other': 'Diğer',
    });
    return '$_temp0';
  }

  @override
  String get paymentMethodLabel => 'Yöntem';

  @override
  String get paymentAmount => 'Tutar (USD)';

  @override
  String get paymentReference => 'Referans veya işlem numarası';

  @override
  String get paymentReported => 'Ödeme bildirildi. Tedarikçi onaylayacak.';

  @override
  String paymentConfirmedOn(String date) {
    return '$date onaylandı';
  }

  @override
  String get paymentAwaiting => 'onay bekliyor';

  @override
  String get confirmDelivery => 'Teslim aldım';

  @override
  String get openConversation => 'Konuşmayı aç';

  @override
  String get selectOrder => 'Bir sipariş seçin';

  @override
  String get closedLabel => 'kapandı';

  @override
  String transitDays(int count) {
    return '$count gün yol';
  }

  @override
  String get share => 'Paylaş';

  @override
  String get rfqsTitle => 'Teklif talepleri';

  @override
  String get rfqsLead => 'Tedarikçiler size ilk mesajı atamaz; yalnız açık taleplere yanıt verir.';

  @override
  String get rfqNew => 'Yeni talep';

  @override
  String rfqQuotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count teklif',
      one: '1 teklif',
      zero: 'teklif yok',
    );
    return '$_temp0';
  }

  @override
  String rfqTarget(String price) {
    return 'hedef $price';
  }

  @override
  String rfqNeededBy(String date) {
    return 'son tarih $date';
  }

  @override
  String get rfqVerifiedBuyer => 'Doğrulanmış alıcı';

  @override
  String get rfqMine => 'Sizin';

  @override
  String rfqExpires(String date) {
    return '$date tarihinde kapanır';
  }

  @override
  String get rfqFilterAll => 'Tümü';

  @override
  String get rfqFilterMine => 'Taleplerim';

  @override
  String get rfqFormTitle => 'Ne arıyorsunuz';

  @override
  String get rfqFormTitleHint => 'Örn.: Özel marka 400 g spagetti';

  @override
  String get rfqFormDetails => 'Ayrıntılar: ölçü, kalite, ambalaj';

  @override
  String get rfqFormQty => 'Miktar';

  @override
  String get rfqFormUnit => 'Birim';

  @override
  String get rfqFormPort => 'Varış limanı';

  @override
  String get rfqFormTarget => 'Hedef fiyat USD (isteğe bağlı)';

  @override
  String get rfqPublish => 'Talebi yayınla';

  @override
  String get rfqPublished => 'Talep yayınlandı. Doğrulanmış tedarikçiler teklif verebilir.';

  @override
  String get rfqFormInvalid => 'Başlık (en az 4 karakter) ve sıfırdan büyük miktar girin.';

  @override
  String get selectRfq => 'Bir talep seçin';

  @override
  String get rfqDetails => 'Ayrıntılar';

  @override
  String rfqOriginal(String lang) {
    return '$lang yayınlandı';
  }

  @override
  String minutesAgo(int count) {
    return '$count dk önce';
  }

  @override
  String hoursAgo(int count) {
    return '$count sa önce';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count gün önce', one: 'dün');
    return '$_temp0';
  }

  @override
  String get justNow => 'şimdi';

  @override
  String durationMinutes(int count) {
    return '~$count dk';
  }

  @override
  String durationHours(String count) {
    return '~$count sa';
  }

  @override
  String get accountTitle => 'Hesap';

  @override
  String get companyTitle => 'Şirket';

  @override
  String get profileTitle => 'Kullanıcı';

  @override
  String roleName(String role) {
    String _temp0 = intl.Intl.selectLogic(role, {
      'buyer': 'Alıcı',
      'supplier': 'Tedarikçi',
      'admin': 'Yönetici',
      'other': '$role',
    });
    return '$_temp0';
  }

  @override
  String get preferencesTitle => 'Tercihler';

  @override
  String get language => 'Dil';

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get defaultPort => 'Varsayılan varış limanı';

  @override
  String get dataSaver => 'Veri tasarrufu';

  @override
  String get dataSaverBody => 'Küçük görseller; fotoğraflar dokununca yüklenir.';

  @override
  String get demoTitle => 'Örnek veri';

  @override
  String get demoBody => 'Bu sürüm örnek veriyle çalışır. Sunucu bağlantısı bir sonraki teslimde açılır.';

  @override
  String get developerTitle => 'Geliştirme';

  @override
  String get simulateOffline => 'Bağlantı yokmuş gibi davran';

  @override
  String get componentGallery => 'Bileşen galerisi';

  @override
  String get signOut => 'Çıkış yap';

  @override
  String ordersSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aktif sipariş',
      one: '1 aktif sipariş',
    );
    return '$_temp0';
  }

  @override
  String get loading => 'Yükleniyor…';

  @override
  String get errorTitle => 'Yüklenemedi';

  @override
  String get errorBody => 'Bağlantınızı kontrol edip yeniden deneyin.';

  @override
  String get errorOffline => 'Bağlantı yok. Bağlantı gelince yeniden deneyin.';

  @override
  String get retry => 'Yeniden dene';

  @override
  String get offlineBanner => 'Bağlantı yok · kayıtlı veriler gösteriliyor';

  @override
  String offlineQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mesaj kuyrukta',
      one: '1 mesaj kuyrukta',
    );
    return '$_temp0';
  }

  @override
  String get back => 'Geri';

  @override
  String get close => 'Kapat';

  @override
  String get notFound => 'Bu sayfayı bulamadık.';

  @override
  String get goHome => 'Pazara dön';

  @override
  String get galleryTitle => 'Bileşen galerisi';

  @override
  String get galleryButtons => 'Düğmeler';

  @override
  String get galleryInputs => 'Alanlar ve filtreler';

  @override
  String get galleryStates => 'Durumlar';

  @override
  String get galleryPrice => 'Fiyat ve indirilmiş maliyet';

  @override
  String get galleryLogistics => 'Lojistik';

  @override
  String get galleryCards => 'Kartlar';

  @override
  String get galleryChat => 'Konuşma';

  @override
  String get galleryOrder => 'Sipariş takibi';

  @override
  String get sampleLabel => 'Etiket';

  @override
  String get sampleDisabled => 'Devre dışı';

  @override
  String get sampleOutline => 'İkincil';

  @override
  String get sampleGhost => 'Üçüncül';

  @override
  String get sampleDanger => 'Reddet';

  @override
  String get menuView => 'Görünüm';

  @override
  String get menuGo => 'Git';

  @override
  String get menuSearch => 'Ara';

  @override
  String get menuToggleTheme => 'Temayı değiştir';

  @override
  String rfqQuotesLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'teklif', one: 'teklif');
    return '$_temp0';
  }

  @override
  String get menuWindow => 'Pencere';

  @override
  String get whatsapp => 'WhatsApp';

  @override
  String get factTarget => 'Hedef fiyat';

  @override
  String get factNeededBy => 'İstenen tarih';

  @override
  String get factExpires => 'Kapanış';

  @override
  String get emailLabel => 'E-posta';

  @override
  String get phoneLabel => 'Telefon';

  @override
  String get locationLabel => 'Konum';

  @override
  String get bdFreightMissing => 'navlun oranı yok; toplam navlunsuz';

  @override
  String lastUpdated(String when) {
    return '$when güncellendi';
  }

  @override
  String loadMore(int count) {
    return '$count tane daha yükle';
  }

  @override
  String photoCredit(String author, String license) {
    return 'Fotoğraf: $author · $license';
  }

  @override
  String landedRange(String low, String high) {
    return '$low ile $high arası';
  }

  @override
  String dutyBasisHs(String prefix) {
    return 'Gümrük vergisi $prefix pozisyonuna göre';
  }

  @override
  String dutyBasisChapter(String chapter) {
    return 'Gümrük vergisi $chapter. fasla göre';
  }

  @override
  String get dutyBasisDefault => 'Genel tahmini vergi (bu kod için veri yok)';

  @override
  String dutyRange(String low, String high) {
    return 'aralık $low–$high';
  }

  @override
  String confidenceLevel(String level) {
    String _temp0 = intl.Intl.selectLogic(level, {
      'high': 'güven yüksek',
      'medium': 'güven orta',
      'low': 'güven düşük',
      'other': 'veri yok',
    });
    return '$_temp0';
  }

  @override
  String freightProxyNote(String asOf) {
    return 'Referans navlun ($asOf): Türkiye çıkışlı yayımlanmış tarife yok; gerçek tutar değişebilir.';
  }

  @override
  String get freightMissingNote => 'Bu rota için navlun oranı yok: toplam navlunsuz.';

  @override
  String get retrySend => 'Yeniden dene';

  @override
  String get moreFromSupplier => 'Bu tedarikçiden diğerleri';

  @override
  String get customerSince => 'Alıcı';

  @override
  String get acctEditProfile => 'Profili düzenle';

  @override
  String get acctFullName => 'Ad soyad';

  @override
  String get acctPhone => 'Telefon';

  @override
  String get acctWhatsapp => 'WhatsApp';

  @override
  String get acctPhoneHint => '+90 532 123 4567';

  @override
  String get acctPhoneHelp => 'Ülke kodlu uluslararası biçim, ör. +90 532 123 4567.';

  @override
  String acctPhoneProblem(String problem) {
    String _temp0 = intl.Intl.selectLogic(problem, {
      'notInternational': '+ ve ülke koduyla başlayın',
      'badCharacters': 'Yalnız rakam, boşluk ve + kullanın',
      'tooShort': 'Numara çok kısa',
      'tooLong': 'Numara çok uzun (en çok 15 hane)',
      'other': 'Geçersiz numara',
    });
    return '$_temp0';
  }

  @override
  String get acctNameRequired => 'Adınızı yazın';

  @override
  String get acctSave => 'Kaydet';

  @override
  String get acctSaved => 'Değişiklikler kaydedildi';

  @override
  String get acctSyncFailed => 'Hesabınıza kaydedilemedi; değişiklik yalnız bu cihazda kaldı.';

  @override
  String get acctSecurity => 'Güvenlik';

  @override
  String get acctChangePassword => 'Şifreyi değiştir';

  @override
  String get acctNewPassword => 'Yeni şifre';

  @override
  String get acctRepeatPassword => 'Şifreyi tekrarlayın';

  @override
  String get acctPasswordShort => 'En az 8 karakter';

  @override
  String get acctPasswordMismatch => 'Şifreler eşleşmiyor';

  @override
  String get acctPasswordChanged => 'Şifre güncellendi';

  @override
  String get acctShortcuts => 'Listelerim';

  @override
  String get acctStorage => 'Depolama';

  @override
  String get acctImageCache => 'Görsel önbelleği';

  @override
  String acctImageCacheBody(String size, String limit) {
    return '$size / en çok $limit; en az kullanılan silinir.';
  }

  @override
  String get acctClearCache => 'Önbelleği temizle';

  @override
  String acctCacheCleared(String size) {
    return '$size boşaltıldı';
  }

  @override
  String get acctAbout => 'Hakkında';

  @override
  String acctVersion(String version) {
    return 'Sürüm $version';
  }

  @override
  String get acctDataSaverSynced => 'Hesabınıza da kaydedilir.';

  @override
  String get acctWhatsappLabel => 'WhatsApp';

  @override
  String get acctSignOutPendingTitle => 'Çıkış yapılsın mı?';

  @override
  String acctSignOutPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bu cihazda gönderilmemiş $count mesaj var. Çıkış yaparsanız silinir.',
      one: 'Bu cihazda gönderilmemiş 1 mesaj var. Çıkış yaparsanız silinir.',
    );
    return '$_temp0';
  }

  @override
  String get authSignInTitle => 'Giriş yap';

  @override
  String get authSignInLead => 'Tedarikçilere yazmak, teklif istemek ve siparişleri izlemek için.';

  @override
  String get authEmail => 'E-posta';

  @override
  String get authPassword => 'Şifre';

  @override
  String get authPasswordHint => 'En az 8 karakter';

  @override
  String get authSignIn => 'Giriş yap';

  @override
  String get authNoAccount => 'Hesabınız yok mu?';

  @override
  String get authCreateAccount => 'Hesap oluştur';

  @override
  String get authHaveAccount => 'Hesabınız var mı?';

  @override
  String get authSignUpTitle => 'Hesap oluştur';

  @override
  String get authSignUpLead => 'Şirket başına bir hesap. Ardından şirket bilgilerini soracağız.';

  @override
  String get authAccountType => 'Hesap türü';

  @override
  String get authBuyerOption => 'Alıcı — Venezuela';

  @override
  String get authBuyerHint => 'Türkiye\'den ürün ithal ediyorum';

  @override
  String get authSupplierOption => 'Tedarikçi — Türkiye';

  @override
  String get authSupplierHint => 'Venezuela\'ya ihracat yapıyorum';

  @override
  String get authOnboardingTitle => 'Kaydınızı tamamlayın';

  @override
  String get authOnboardingLead => 'Bu bilgiler tekliflerinizde, siparişlerinizde ve mesajlarınızda görünür.';

  @override
  String get authFullName => 'Ad soyad';

  @override
  String get authCompanyName => 'Şirket adı';

  @override
  String get authState => 'Eyalet';

  @override
  String get authProvince => 'İl';

  @override
  String get authCity => 'Şehir / ilçe';

  @override
  String get authPhone => 'Telefon / WhatsApp';

  @override
  String get authFinish => 'Kaydet ve devam et';

  @override
  String get authRequiredTitle => 'Devam etmek için giriş yapın';

  @override
  String get authBrowse => 'Pazara göz atmaya devam et';

  @override
  String get authInvalidForm => 'E-postayı ve şifreyi kontrol edin (en az 6 karakter).';

  @override
  String get authOnboardingInvalid => 'Ad ve şirket adını girin (en az 2 karakter).';

  @override
  String get authDemoAccounts => 'Deneme hesapları';

  @override
  String authSignedInAs(String email) {
    return '$email olarak giriş yapıldı';
  }

  @override
  String get authMarketToday => 'Bugün pazarda';

  @override
  String get authSignUpInvalidForm => 'E-postayı ve şifreyi kontrol edin (en az 8 karakter).';

  @override
  String get netRestored => 'Bağlantı geri geldi';

  @override
  String netSending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mesaj gönderiliyor…',
      one: '1 mesaj gönderiliyor…',
    );
    return '$_temp0';
  }

  @override
  String netSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mesaj gönderildi',
      one: '1 mesaj gönderildi',
    );
    return '$_temp0';
  }

  @override
  String get errOffline => 'Bağlantı yok. Bağlantı gelince yeniden denenecek.';

  @override
  String get errTimeout => 'Sunucu zamanında yanıt vermedi.';

  @override
  String get errRateLimited => 'Kısa sürede çok fazla istek. Biraz bekleyin.';

  @override
  String get errNotAuthenticated => 'Devam etmek için giriş yapın.';

  @override
  String get errNotOnboarded => 'Devam etmek için kaydınızı tamamlayın.';

  @override
  String get errForbidden => 'Hesabınızın bu işlem için yetkisi yok.';

  @override
  String get errInvalidCredentials => 'E-posta veya şifre hatalı.';

  @override
  String get errEmailTaken => 'Bu e-postayla kayıtlı bir hesap var.';

  @override
  String get errWeakPassword => 'Şifre en az 6 karakter olmalı.';

  @override
  String get errInvalidEmail => 'E-postayı kontrol edin.';

  @override
  String get errAlreadyOnboarded => 'Bu hesap başka bir türle kayıtlı.';

  @override
  String get errInvalidTransition => 'Bu adım artık geçerli değil; durum değişti.';

  @override
  String get errQuoteExpired => 'Teklifin süresi doldu.';

  @override
  String get errRfqClosed => 'Talep artık açık değil.';

  @override
  String get errOrderNotPayable => 'Sipariş bu durumda ödeme kabul etmiyor.';

  @override
  String get errNoPrice => 'Ürünün fiyatı girilmemiş.';

  @override
  String get errInvalidInput => 'Girilen bilgileri kontrol edin.';

  @override
  String get errNotFound => 'Aradığınızı bulamadık.';

  @override
  String get errTranslationUnavailable => 'Çeviri şu an yok.';

  @override
  String get errUnknown => 'Bir şeyler ters gitti. Yeniden deneyin.';

  @override
  String get errFileTooLarge => 'Dosya 25 MB\'ı aşıyor. Boyutu küçültün ya da daha hafif bir PDF gönderin.';

  @override
  String get errUnsupportedFile => 'Desteklenmeyen biçim. PDF, JPG, PNG ya da WebP kullanın.';

  @override
  String get errUploadFailed => 'Dosya yüklenemedi. Tekrar deneyin.';

  @override
  String get errOrderNotDelivered => 'Yalnız teslim edilmiş sipariş değerlendirilebilir.';

  @override
  String get errAlreadyReviewed => 'Bu sipariş zaten değerlendirildi.';

  @override
  String get errAlreadyRequested => 'Doğrulama isteğiniz zaten işlemde ya da şirket zaten doğrulanmış.';

  @override
  String get errMissingCompanyDetails =>
      'Doğrulama istemeden önce ticari unvanı ve vergi numarasını (web panelinden) doldurun.';

  @override
  String get errSamePassword => 'Yeni şifre mevcut şifreden farklı olmalı.';

  @override
  String get favTitle => 'Favoriler';

  @override
  String get favAdd => 'Favorilere ekle';

  @override
  String get favRemove => 'Favorilerden çıkar';

  @override
  String favCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün kayıtlı',
      one: '1 ürün kayıtlı',
    );
    return '$_temp0';
  }

  @override
  String get favEmpty => 'Henüz favoriniz yok';

  @override
  String get favEmptyBody => 'Bir üründeki işarete dokunarak buraya kaydedin, sonra karşılaştırın.';

  @override
  String get favGoMarket => 'Pazara git';

  @override
  String get favFailed => 'Favorileriniz güncellenemedi.';

  @override
  String bdFreightMixed(int count, String cbm) {
    return '$count × tam 40HC + $cbm LCL';
  }

  @override
  String get bdFreightEstimate => 'Tahmini navlun; gönderimi alıcı ve tedarikçi ayarlar.';

  @override
  String get notifTitle => 'Bildirimler';

  @override
  String notifBellUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bildirimler, $count okunmamış',
      one: 'Bildirimler, 1 okunmamış',
    );
    return '$_temp0';
  }

  @override
  String get notifMarkAll => 'Tümünü okundu yap';

  @override
  String get notifEmpty => 'Bildiriminiz yok';

  @override
  String get notifEmptyBody =>
      'Teklifler, sipariş durum değişiklikleri, ödemeler ve şirket doğrulaması burada görünür.';

  @override
  String get notifClose => 'Bildirimleri kapat';

  @override
  String get notifSupplierWord => 'bir tedarikçi';

  @override
  String get notifBuyerWord => 'bir alıcı';

  @override
  String notifQuoteReceivedTitle(String who) {
    return '$who yeni bir teklif gönderdi';
  }

  @override
  String notifRfqQuoteTitle(String who) {
    return '$who talebinize teklif verdi';
  }

  @override
  String notifQuoteAcceptedTitle(String who) {
    return '$who teklifinizi kabul etti';
  }

  @override
  String notifQuoteDeclinedTitle(String who) {
    return '$who teklifinizi reddetti';
  }

  @override
  String notifOrderStatusTitle(String number, String status) {
    return 'Sipariş $number: $status';
  }

  @override
  String notifOrderStatusNoNumber(String status) {
    return 'Siparişiniz: $status';
  }

  @override
  String notifOrderUpdated(String number) {
    return 'Sipariş $number güncellendi';
  }

  @override
  String get notifOrderUpdatedPlain => 'Siparişiniz güncellendi';

  @override
  String notifPaymentReported(String amount) {
    return 'Ödeme bildirildi: $amount';
  }

  @override
  String get notifPaymentReportedPlain => 'Ödeme bildirildi';

  @override
  String notifPaymentConfirmed(String amount) {
    return 'Ödeme onaylandı: $amount';
  }

  @override
  String get notifPaymentConfirmedPlain => 'Ödeme onaylandı';

  @override
  String get notifVerificationVerified => 'Şirketiniz doğrulandı';

  @override
  String get notifVerificationRejected => 'Doğrulama reddedildi';

  @override
  String get notifVerificationPending => 'Doğrulama inceleniyor';

  @override
  String get notifVerificationOther => 'Doğrulama durumu güncellendi';

  @override
  String get notifUnknownTitle => 'Yeni bildirim';

  @override
  String notifTotal(String amount) {
    return 'Toplam $amount';
  }

  @override
  String notifRfqRef(String title) {
    return 'Talep: $title';
  }

  @override
  String notifOrderRef(String number) {
    return 'Sipariş $number';
  }

  @override
  String notifNote(String note) {
    return 'Not: $note';
  }

  @override
  String get notifOpenFailed => 'Okundu olarak işaretlenemedi. Tekrar deneyin.';

  @override
  String get orderFlowNeedsYou => 'Sizden eylem bekleyenler';

  @override
  String get orderFlowOthers => 'Diğer siparişler';

  @override
  String orderFlowNextSupplier(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Alıcı avans ödesin diye proforma gönderin.',
      'proforma_sent': 'Alıcının ödemesi bekleniyor.',
      'payment_reported': 'Alıcı ödeme bildirdi: kontrol edip onaylayın.',
      'payment_confirmed': 'Ödeme onaylandı. Üretime başlayın.',
      'in_production': 'Üretimde. Yüklemeye hazır olunca bildirin.',
      'ready_to_ship': 'Yüklemeyi kaydedin: gemi, konşimento ve belge.',
      'shipped': 'Yolda. Gümrüğe varınca işaretleyin.',
      'in_customs': 'Gümrükte. Teslimi alıcı onaylar.',
      'delivered': 'Teslim edildi.',
      'cancelled': 'Sipariş iptal edildi.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get orderFlowSendProforma => 'Proforma gönder';

  @override
  String get orderFlowConfirmPayment => 'Ödemeyi onayla';

  @override
  String get orderFlowStartProduction => 'Üretime başla';

  @override
  String get orderFlowReadyToShip => 'Yüklemeye hazır';

  @override
  String get orderFlowMarkShipped => 'Yüklendi olarak kaydet';

  @override
  String get orderFlowMarkCustoms => 'Gümrüğe ulaştı';

  @override
  String get orderFlowReportMore => 'Başka ödeme bildir';

  @override
  String get orderFlowReview => 'Tedarikçiyi değerlendir';

  @override
  String get orderFlowCancel => 'Siparişi iptal et';

  @override
  String orderFlowCancelTitle(String number) {
    return '$number siparişi iptal edilsin mi?';
  }

  @override
  String get orderFlowCancelBody => 'Yalnız yüklemeden önce mümkündür. Karşı taraf gerekçeyi görür.';

  @override
  String get orderFlowCancelReason => 'Gerekçe (zorunlu)';

  @override
  String get orderFlowCancelReasonRequired => 'İptal gerekçesini yazın.';

  @override
  String orderFlowCancelledNote(String note) {
    return 'Gerekçe: $note';
  }

  @override
  String orderFlowAdvanceBody(String status) {
    return 'Sipariş «$status» durumuna geçer. Karşı tarafa bildirim gider.';
  }

  @override
  String get orderFlowUpdated => 'Sipariş güncellendi.';

  @override
  String get orderFlowNote => 'Not (isteğe bağlı)';

  @override
  String get orderFlowDocProforma => 'Proforma (PDF ya da görsel)';

  @override
  String get orderFlowDocProof => 'Ödeme dekontu (isteğe bağlı)';

  @override
  String get orderFlowDocShipping => 'Konşimento ya da yükleme belgesi (isteğe bağlı)';

  @override
  String get orderFlowDocRequired => 'Proformayı ekleyin.';

  @override
  String get orderFlowShipRequired => 'Gemi adını ve konşimento numarasını girin.';

  @override
  String get orderFlowVessel => 'Gemi';

  @override
  String get orderFlowBl => 'Konşimento numarası';

  @override
  String get orderFlowPick => 'Dosya seç';

  @override
  String get orderFlowReplace => 'Değiştir';

  @override
  String get orderFlowFileHint => 'PDF, JPG, PNG ya da WebP · en çok 25 MB. Fotoğraflar 1600 px\'e küçültülür.';

  @override
  String orderFlowUploading(String pct) {
    return 'Yükleniyor… $pct';
  }

  @override
  String get orderFlowRetry => 'Tekrar dene';

  @override
  String orderFlowBalance(String amount) {
    return 'Kalan $amount';
  }

  @override
  String orderFlowConfirmPaymentTitle(String amount) {
    return '$amount ödemesi onaylansın mı?';
  }

  @override
  String get orderFlowConfirmPaymentBody => 'Yalnız para hesabınıza geçtiyse onaylayın.';

  @override
  String get orderFlowPaymentConfirmed => 'Ödeme onaylandı.';

  @override
  String get orderFlowViewProof => 'Dekontu aç';

  @override
  String get orderFlowDocuments => 'Belgeler';

  @override
  String get orderFlowNoDocuments => 'Henüz belge yok.';

  @override
  String orderFlowDocKind(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'proforma_sent': 'Proforma',
      'payment_reported': 'Ödeme dekontu',
      'shipped': 'Yükleme belgesi',
      'other': 'Belge',
    });
    return '$_temp0';
  }

  @override
  String get orderFlowOpen => 'Aç';

  @override
  String get orderFlowDocOpenFailed => 'Belge açılamadı.';

  @override
  String get orderFlowRating => 'Puan';

  @override
  String get orderFlowRatingRequired => '1–5 yıldız seçin.';

  @override
  String orderFlowStars(int n) {
    return '5 üzerinden $n';
  }

  @override
  String get orderFlowComment => 'Yorum (isteğe bağlı)';

  @override
  String get orderFlowSendReview => 'Değerlendirmeyi gönder';

  @override
  String orderFlowReviewed(int n) {
    return 'Değerlendirmeniz: 5 üzerinden $n';
  }

  @override
  String get productSampleRequest => 'Numune iste';

  @override
  String productSampleDraft(String product) {
    return '$product için numune rica ediyorum. Numune ve Venezuela\'ya gönderim ücreti ile teslim süresi nedir?';
  }

  @override
  String get quoteFormTitle => 'Yeni teklif';

  @override
  String get quoteFormSend => 'Teklif gönder';

  @override
  String get quoteFormSent => 'Teklif gönderildi.';

  @override
  String get quoteFormItems => 'Ürünler ve kalemler';

  @override
  String get quoteFormAddLine => 'Kalem ekle';

  @override
  String get quoteFormFreeLine => 'Serbest kalem';

  @override
  String get quoteFormRemoveLine => 'Kalemi kaldır';

  @override
  String get quoteFormUnit => 'Birim';

  @override
  String get quoteFormCbm => 'm³';

  @override
  String get quoteFormNoProducts => 'Henüz ürününüz yok; serbest kalem kullanın.';

  @override
  String quoteFormUseTier(String price) {
    return 'Kademe fiyatını kullan: $price';
  }

  @override
  String quoteFormBelowMoq(String moq) {
    return 'Asgari miktarın altında ($moq)';
  }

  @override
  String get quoteFormTerms => 'Koşullar';

  @override
  String get quoteFormIncoterm => 'Incoterm';

  @override
  String get quoteFormOrigin => 'Çıkış limanı';

  @override
  String get quoteFormDest => 'Varış limanı';

  @override
  String get quoteFormFreight => 'Deniz navlunu USD';

  @override
  String get quoteFormLead => 'Üretim (gün)';

  @override
  String get quoteFormValidDays => 'Geçerlilik (gün)';

  @override
  String quoteFormValidUntil(String date) {
    return '$date tarihine kadar';
  }

  @override
  String get quoteFormPayment => 'Ödeme şartı';

  @override
  String get quoteFormPaymentOther => 'Ödeme şartını yazın';

  @override
  String quoteFormPreset(String key) {
    String _temp0 = intl.Intl.selectLogic(key, {
      'adv30bl70': '%30 peşin, %70 konşimento kopyasına karşı',
      'adv50': '%50 peşin, %50 yükleme öncesi',
      'adv100': '%100 peşin',
      'lc': 'Görüldüğünde ödemeli akreditif',
      'cad': 'Vesaik mukabili (CAD)',
      'other': 'Diğer',
    });
    return '$_temp0';
  }

  @override
  String get quoteFormNotes => 'Alıcıya not';

  @override
  String get quoteFormLinkRfq => 'Bağlı talep';

  @override
  String get quoteFormNoRfq => 'Bağlı değil';

  @override
  String quoteFormRfqAsked(String qty, String port) {
    return 'İstenen $qty · $port';
  }

  @override
  String quoteFormFill(String pct) {
    return '40HC\'nin $pct\'i';
  }

  @override
  String get quoteFormErrNoItems => 'En az bir kalem ekleyin.';

  @override
  String quoteFormErrLine(int line) {
    return '$line. kalemi kontrol edin: açıklama, miktar ve fiyat.';
  }

  @override
  String get quoteFormErrFreight => 'CFR/CIF için navlunu girin.';

  @override
  String get quoteFormErrDest => 'Varış limanını seçin.';

  @override
  String get quoteFormErrValid => 'Geçerlilik bugünden önce olamaz.';

  @override
  String get quoteFormErrLead => 'Üretim gününü girin.';

  @override
  String get quoteFormErrPayment => 'Ödeme şartını girin.';

  @override
  String get quoteFlowFreight => 'Navlun';

  @override
  String get quoteFlowWithdraw => 'Teklifi geri çek';

  @override
  String quoteFlowWithdrawTitle(String number) {
    return '$number teklifi geri çekilsin mi?';
  }

  @override
  String get quoteFlowWithdrawBody => 'Alıcı geri çektiğinizi görür. Sonra yenisini gönderebilirsiniz.';

  @override
  String quoteFlowSysWithdrawn(String number) {
    return '$number teklifi geri çekildi';
  }

  @override
  String get rfqFlowQuote => 'Teklif ver';

  @override
  String get rfqFlowQuoteAgain => 'Yeni teklif gönder';

  @override
  String get rfqFlowQuoted => 'Teklif verildi';

  @override
  String get rfqFlowQuotedHint => 'Bu talebe teklif gönderdiniz.';

  @override
  String get rfqFlowCardTitle => 'Teklif talebi';

  @override
  String get rfqsEmptyTitle => 'Açık talep yok';

  @override
  String get rfqFormNumberInvalid => 'Sayıları kontrol edin: ondalık için virgül (2,5), binlik için nokta (1.000).';

  @override
  String rfqStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'open': 'Açık',
      'awarded': 'Sonuçlandı',
      'closed': 'Kapandı',
      'expired': 'Süresi doldu',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get errAmountOverBalance => 'Tutar kalan bakiyeyi %10\'dan fazla aşıyor.';

  @override
  String get errFreightNotAllowed => 'FOB veya EXW\'de navlunu alıcı öder: navlun girmeyin.';

  @override
  String get errReauthNeeded => 'Güvenlik için çıkış yapıp yeniden giriş yapın, sonra şifreyi değiştirin.';

  @override
  String get navMyProducts => 'Ürünlerim';

  @override
  String get supplierStatusActive => 'Yayında';

  @override
  String get supplierStatusPaused => 'Duraklatıldı';

  @override
  String get supplierStatusDraft => 'Taslak';

  @override
  String get supplierOpenWebPanel => 'Web panelini aç';

  @override
  String get supplierWebPanelProducts => 'Yeni ürün, fotoğraf ve metinler web panelinden girilir.';

  @override
  String get supplierWebPanelCompany => 'Şirket bilgileri, logo ve kapak web panelinden düzenlenir.';

  @override
  String get supplierTierQtyInvalid => 'Geçersiz miktar';

  @override
  String get supplierTierPriceInvalid => 'Geçersiz fiyat';

  @override
  String get supplierTierOrderQty => 'Miktar önceki kademeden büyük olmalı';

  @override
  String get supplierTierOrderPrice => 'Fiyat önceki kademeden düşük olmalı';

  @override
  String get supplierTierFirstMoq => 'İlk kademe asgari sipariş miktarında başlamalı';

  @override
  String supplierTierQtyHint(String unit) {
    return 'Başlangıç ($unit)';
  }

  @override
  String get supplierTierPriceHint => 'USD / birim';

  @override
  String get supplierTierRemove => 'Kademeyi kaldır';

  @override
  String supplierMoqLabel(String unit) {
    return 'Asgari sipariş ($unit)';
  }

  @override
  String get supplierMoqInvalid => '0\'dan büyük bir miktar girin';

  @override
  String get supplierLeadTimeLabel => 'Üretim süresi (gün)';

  @override
  String get supplierLeadTimeInvalid => '0–365 arası tam gün';

  @override
  String get supplierTiersTitle => 'Miktara göre fiyat (FOB)';

  @override
  String get supplierTiersHint => 'Miktar artan, fiyat azalan. İlk kademe asgari sipariştir.';

  @override
  String get supplierTierQtyCol => 'Başlangıç';

  @override
  String get supplierTierPriceCol => 'FOB USD / birim';

  @override
  String get supplierTierNeedOne => 'En az bir fiyat kademesi ekleyin';

  @override
  String supplierTierTooMany(int count) {
    return 'En çok $count kademe';
  }

  @override
  String get supplierTierAdd => 'Kademe ekle';

  @override
  String supplierTierCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kademe',
      one: '1 kademe',
      zero: 'fiyat yok',
    );
    return '$_temp0';
  }

  @override
  String get supplierNotSavedKept => 'Değişiklikleriniz formda duruyor.';

  @override
  String get supplierSaved => 'Kaydedildi';

  @override
  String get supplierUnsaved => 'Kaydedilmemiş değişiklik';

  @override
  String get supplierSaveTerms => 'Fiyatları kaydet';

  @override
  String get supplierDiscardTitle => 'Değişiklikler atılsın mı?';

  @override
  String get supplierDiscardBody => 'Düzenlenen fiyat ve süreler kaydedilmedi.';

  @override
  String get supplierDiscard => 'At';

  @override
  String get supplierChangedActive => 'Ürün yayında: artık pazarda görünüyor.';

  @override
  String get supplierChangedPaused => 'Ürün duraklatıldı: artık pazarda görünmüyor.';

  @override
  String get supplierChangedDraft => 'Ürün taslağa alındı.';

  @override
  String get supplierEditTerms => 'Fiyat ve süreleri düzenle';

  @override
  String get supplierActionPause => 'Duraklat';

  @override
  String get supplierActionPublish => 'Yayınla';

  @override
  String get supplierViewInMarket => 'Pazarda gör';

  @override
  String get supplierSearchHint => 'Başlık ya da GTİP ile ara';

  @override
  String get supplierClearSearch => 'Aramayı temizle';

  @override
  String get supplierFilterAll => 'Tümü';

  @override
  String get supplierEmptyTitle => 'Henüz ürününüz yok';

  @override
  String get supplierEmptyBody =>
      'İlk ürünü web panelinden girin; burada yayınlayabilir, duraklatabilir ve fiyatları düzenleyebilirsiniz.';

  @override
  String get supplierEmptyFilter => 'Süzgece uyan ürün yok';

  @override
  String get supplierCompanyProfile => 'Şirket profili';

  @override
  String get supplierWarnNoPrice => 'Fiyat yok';

  @override
  String get supplierWarnNoPacking => 'Ambalaj yok: navlun hesaplanmaz';

  @override
  String supplierWarnMissingLangs(String langs) {
    return '$langs eksik';
  }

  @override
  String supplierChangeStatus(String status) {
    return 'Durum: $status. Değiştir';
  }

  @override
  String get supplierColProduct => 'Ürün';

  @override
  String get supplierColStatus => 'Durum';

  @override
  String get supplierColMoq => 'Asgari sip.';

  @override
  String get supplierColFob => 'FOB (MOQ → en iyi)';

  @override
  String get supplierColLead => 'Süre';

  @override
  String get supplierFobPort => 'Çıkış limanı';

  @override
  String get supplierHsCode => 'GTİP';

  @override
  String get supplierPacking => 'Ambalaj (adet/koli · m³)';

  @override
  String get supplierUpdated => 'Güncellendi';

  @override
  String get supplierOverviewTitle => 'Kataloğunuz';

  @override
  String get supplierOverviewBody =>
      'Asgari siparişi, süreyi ve miktara göre fiyatları düzenlemek için bir ürün seçin.';

  @override
  String get supplierOverviewMissingLangs => 'Çevirisi eksik';

  @override
  String get supplierOverviewKeys => 'Klavye: ↑ ↓ ile seçin · sağ tık: diğer eylemler · Esc kapatır';

  @override
  String get supplierStorefront => 'Tedarikçi vitrini';

  @override
  String get supplierFactExportSince => 'İhracat başlangıcı';

  @override
  String get supplierFactFounded => 'Kuruluş';

  @override
  String get supplierFactEmployees => 'Çalışan';

  @override
  String get supplierFactPort => 'Ana liman';

  @override
  String get supplierFactProducts => 'Yayındaki ürün';

  @override
  String get supplierFactLead => 'En kısa süre';

  @override
  String supplierAboutOriginal(String lang) {
    return 'Özgün metin $lang; çeviri yok.';
  }

  @override
  String get supplierContact => 'İletişime geç';

  @override
  String get supplierReviewsTitle => 'Değerlendirmeler';

  @override
  String get supplierReviewsEmpty =>
      'Yalnız teslim edilmiş siparişi olan alıcı değerlendirebilir. Henüz değerlendirme yok.';

  @override
  String get supplierProductsTitle => 'Ürünler';

  @override
  String get supplierProductsEmpty => 'Bu tedarikçinin yayında ürünü yok.';

  @override
  String get supplierPublicSection => 'Herkese açık bilgiler';

  @override
  String get supplierPublicHint => 'Vitrininizde görünür.';

  @override
  String get supplierFieldName => 'Ticari ad';

  @override
  String get supplierFieldPlace => 'Konum';

  @override
  String get supplierFieldCerts => 'Sertifikalar';

  @override
  String get supplierFieldWebsite => 'Web sitesi';

  @override
  String get supplierFieldAbout => 'Şirket hakkında';

  @override
  String get supplierSeeStorefront => 'Vitrinimi gör';

  @override
  String get supplierPrivateSection => 'Vergi ve unvan bilgileri';

  @override
  String get supplierPrivateHint => 'Herkese açık değildir: yalnız siz ve doğrulama ekibi görür.';

  @override
  String get supplierFieldLegalName => 'Ticari unvan';

  @override
  String get supplierFieldTaxIdTr => 'Vergi numarası (VKN)';

  @override
  String get supplierFieldTaxIdVe => 'RIF';

  @override
  String get supplierFieldAddress => 'Adres';

  @override
  String get supplierVerifTitle => 'Doğrulama';

  @override
  String get supplierVerifVerified => 'Şirket doğrulandı: vitrininizde rozet görünür.';

  @override
  String supplierVerifPending(String date) {
    return 'İstek $date tarihinde gönderildi. Ekip unvan ve vergi numarasını inceliyor.';
  }

  @override
  String get supplierVerifRejected => 'Doğrulama reddedildi. Bilgileri düzeltip yeniden isteyin.';

  @override
  String get supplierVerifNone => 'Doğrulanmadı. Alıcılar doğrulama rozetini vitrininizde ve ürünlerinizde görür.';

  @override
  String supplierVerifAdminNote(String note) {
    return 'Gerekçe: $note';
  }

  @override
  String get supplierVerifNoteLabel => 'Ekibe not (isteğe bağlı)';

  @override
  String get supplierVerifNoteHint => 'Örn.: ticaret sicil gazetesi e-postayla gönderildi';

  @override
  String get supplierVerifRequest => 'Doğrulama iste';
}
