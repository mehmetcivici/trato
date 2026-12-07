// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get navMarket => 'Market';

  @override
  String get navRfqs => 'Requests';

  @override
  String get navMessages => 'Messages';

  @override
  String get navOrders => 'Orders';

  @override
  String get navAccount => 'Account';

  @override
  String get searchHint => 'Search products, suppliers or HS code';

  @override
  String get searchHintShort => 'Search products';

  @override
  String get searchClear => 'Clear search';

  @override
  String get destPortLabel => 'Landed at';

  @override
  String get destPortTitle => 'Destination port';

  @override
  String fxLine(String rate) {
    return 'BCV $rate Bs/USD';
  }

  @override
  String fxUpdated(String date) {
    return 'Official BCV rate, $date';
  }

  @override
  String get categoriesTitle => 'Categories';

  @override
  String get categoriesAll => 'All';

  @override
  String get recentRfqsTitle => 'Recent requests';

  @override
  String get seeAll => 'See all';

  @override
  String get productsTitle => 'Products';

  @override
  String productsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count products', one: '1 product');
    return '$_temp0';
  }

  @override
  String get sortLabel => 'Sort';

  @override
  String get sortRelevance => 'Relevance';

  @override
  String get sortLanded => 'Lowest landed cost';

  @override
  String get sortPrice => 'Lowest FOB price';

  @override
  String get sortNewest => 'Newest';

  @override
  String noResultsTitle(String query) {
    return 'No results for “$query”';
  }

  @override
  String get noResultsBody => 'Try another term, or post a request and let suppliers quote.';

  @override
  String get postRfqCta => 'Post a request';

  @override
  String get filterVerified => 'Verified suppliers only';

  @override
  String landedTag(String port) {
    return 'landed in $port';
  }

  @override
  String fobAt(String port) {
    return 'FOB $port';
  }

  @override
  String perUnit(String unit) {
    return 'per $unit';
  }

  @override
  String moqLine(String qty) {
    return 'Min. $qty';
  }

  @override
  String days(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count days', one: '1 day');
    return '$_temp0';
  }

  @override
  String daysShort(int count) {
    return '$count d';
  }

  @override
  String get estimated => 'estimated';

  @override
  String unitOne(String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'pcs': 'pc',
      'box': 'case',
      'm2': 'm²',
      'm': 'm',
      'kg': 'kg',
      'ton': 't',
      'set': 'set',
      'other': '$unit',
    });
    return '$_temp0';
  }

  @override
  String unitMany(String unit) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'pcs': 'pcs',
      'box': 'cases',
      'm2': 'm²',
      'm': 'm',
      'kg': 'kg',
      'ton': 't',
      'set': 'sets',
      'other': '$unit',
    });
    return '$_temp0';
  }

  @override
  String get tiersTitle => 'FOB price by volume';

  @override
  String get tierColQty => 'Quantity';

  @override
  String tierColPrice(String unit) {
    return 'USD per $unit';
  }

  @override
  String tierFrom(String qty) {
    return 'from $qty';
  }

  @override
  String get tierCurrent => 'your quantity';

  @override
  String get calcTitle => 'Landed cost in Venezuela';

  @override
  String get calcQty => 'Quantity';

  @override
  String get calcPort => 'Destination port';

  @override
  String calcBelowMoq(String qty) {
    return 'Minimum is $qty.';
  }

  @override
  String get bdGoods => 'Goods FOB';

  @override
  String bdGoodsDetail(String qty, String price) {
    return '$qty × $price';
  }

  @override
  String get bdFreight => 'Ocean freight';

  @override
  String bdFreightLcl(String cbm) {
    return '$cbm as consolidated cargo (LCL)';
  }

  @override
  String bdFreightFcl(int count) {
    return '$count × full 40HC';
  }

  @override
  String get bdInsurance => 'Insurance';

  @override
  String get bdCif => 'CIF value';

  @override
  String get bdDuty => 'Import duty';

  @override
  String bdDutyDetail(String pct, String chapter) {
    return '$pct · chapter $chapter';
  }

  @override
  String get bdCustomsFee => 'Customs regime determination fee';

  @override
  String get bdIva => 'VAT (IVA)';

  @override
  String bdTotal(String port) {
    return 'Total landed in $port';
  }

  @override
  String bdPerUnit(String unit) {
    return 'Per $unit';
  }

  @override
  String bdInBs(String rate) {
    return 'In bolívares, BCV rate $rate';
  }

  @override
  String bdCartons(String cartons, String cbm) {
    return '$cartons cartons · $cbm';
  }

  @override
  String get bdNote => 'Estimate, not binding. Excludes customs broker, inland freight and storage.';

  @override
  String get packagingTitle => 'Packing and logistics';

  @override
  String get unitsPerCarton => 'Units per carton';

  @override
  String get cartonCbm => 'Carton volume';

  @override
  String get cartonKg => 'Carton weight';

  @override
  String get cartonsPer40hc => 'Cartons per 40HC';

  @override
  String get hsCode => 'HS code';

  @override
  String get fobPortLabel => 'Port of loading';

  @override
  String get leadTime => 'Production';

  @override
  String get sample => 'Sample';

  @override
  String get sampleYes => 'Available';

  @override
  String get sampleNo => 'Not available';

  @override
  String get specsTitle => 'Specifications';

  @override
  String get descriptionTitle => 'Description';

  @override
  String get contactSupplier => 'Contact supplier';

  @override
  String get shareWhatsapp => 'Share on WhatsApp';

  @override
  String shareProductText(String title, String fob, String landed, String port, String url) {
    return '$title\nFOB $fob · ≈ $landed landed in $port\n$url';
  }

  @override
  String imageCount(int index, int count) {
    return '$index of $count';
  }

  @override
  String get verified => 'Verified';

  @override
  String get verificationPending => 'Verification pending';

  @override
  String get unverified => 'Not verified';

  @override
  String respondsIn(String time) {
    return 'Replies in $time';
  }

  @override
  String exportsSince(String year) {
    return 'Exporting since $year';
  }

  @override
  String employees(String range) {
    return '$range employees';
  }

  @override
  String ratingLine(String avg, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count delivered orders',
      one: '1 delivered order',
    );
    return '$avg of 5 · $_temp0';
  }

  @override
  String get noRatings => 'No reviews yet';

  @override
  String get supplierTitle => 'Supplier';

  @override
  String get conversationsEmptyTitle => 'No conversations yet';

  @override
  String get conversationsEmptyBody => 'Open a product and tap “Contact supplier”.';

  @override
  String get pendingTitle => 'Waiting for your reply';

  @override
  String get pendingEmpty => 'Nothing pending. Quotes and orders that need your action show up here.';

  @override
  String composerHint(String mine, String theirs) {
    return 'Write in $mine; the supplier reads it in $theirs';
  }

  @override
  String get composerHintShort => 'Message';

  @override
  String get send => 'Send';

  @override
  String get sendShortcut => 'Enter to send · Shift+Enter new line';

  @override
  String get attach => 'Attach';

  @override
  String showOriginal(String lang) {
    return 'Show original ($lang)';
  }

  @override
  String get showTranslation => 'Show translation';

  @override
  String translatedFrom(String lang) {
    return 'Translated from $lang';
  }

  @override
  String translationUnavailable(String lang) {
    return 'No translation · original in $lang';
  }

  @override
  String get translationRetry => 'Translate';

  @override
  String showAsReceived(String lang) {
    return 'See as received ($lang)';
  }

  @override
  String langName(String lang) {
    String _temp0 = intl.Intl.selectLogic(lang, {'es': 'Spanish', 'tr': 'Turkish', 'en': 'English', 'other': '$lang'});
    return '$_temp0';
  }

  @override
  String get copyText => 'Copy text';

  @override
  String get copied => 'Copied';

  @override
  String get deliveryQueued => 'Queued · sends when back online';

  @override
  String get deliverySending => 'Sending…';

  @override
  String get deliveryFailed => 'Not sent';

  @override
  String sysQuoteAccepted(String number) {
    return 'Quote $number accepted · order created';
  }

  @override
  String sysQuoteDeclined(String number) {
    return 'Quote $number declined';
  }

  @override
  String sysOrderStatus(String status) {
    return 'Order: $status';
  }

  @override
  String get contextTitle => 'Context';

  @override
  String get contextProduct => 'Product asked about';

  @override
  String get contextQuotes => 'Quotes';

  @override
  String get contextOrder => 'Open order';

  @override
  String get openContext => 'Show context';

  @override
  String get closePane => 'Close pane';

  @override
  String get previewQuote => 'Quote';

  @override
  String get previewProduct => 'Product';

  @override
  String get previewSystem => 'Order update';

  @override
  String get previewImage => 'Image';

  @override
  String get previewFile => 'File';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String unreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count unread', one: '1 unread');
    return '$_temp0';
  }

  @override
  String quoteTitle(String number) {
    return 'Quote $number';
  }

  @override
  String quoteStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'Pending',
      'accepted': 'Accepted',
      'declined': 'Declined',
      'withdrawn': 'Withdrawn',
      'expired': 'Expired',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get colDescription => 'Description';

  @override
  String get colQty => 'Qty';

  @override
  String get colUnitPrice => 'Price';

  @override
  String get colAmount => 'Amount';

  @override
  String quoteTotal(String incoterm, String port) {
    return 'Total $incoterm $port';
  }

  @override
  String get quoteLead => 'Production';

  @override
  String get quoteValid => 'Valid until';

  @override
  String get quotePayment => 'Payment';

  @override
  String get quoteVolume => 'Volume';

  @override
  String get quoteNotes => 'Notes';

  @override
  String get quoteAccept => 'Accept quote';

  @override
  String get quoteDecline => 'Decline';

  @override
  String quoteAcceptTitle(String number) {
    return 'Accept quote $number?';
  }

  @override
  String quoteAcceptBody(String total, String supplier) {
    return 'An order for $total is created with $supplier. Payment happens off-platform and is recorded here.';
  }

  @override
  String quoteDeclineTitle(String number) {
    return 'Decline quote $number?';
  }

  @override
  String get quoteDeclineBody => 'The supplier sees the decline and can send another quote.';

  @override
  String get quoteAccepted => 'Order created';

  @override
  String get viewOrder => 'View order';

  @override
  String get confirm => 'Confirm';

  @override
  String get cancel => 'Cancel';

  @override
  String get ordersEmptyTitle => 'No orders yet';

  @override
  String get ordersEmptyBody => 'When you accept a quote, the order and its tracking show up here.';

  @override
  String orderStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Confirmed',
      'proforma_sent': 'Proforma sent',
      'payment_reported': 'Payment reported',
      'payment_confirmed': 'Payment confirmed',
      'in_production': 'In production',
      'ready_to_ship': 'Ready to ship',
      'shipped': 'Shipped',
      'in_customs': 'In customs',
      'delivered': 'Delivered',
      'cancelled': 'Cancelled',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String orderStatusShort(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Confirmed',
      'proforma_sent': 'Proforma',
      'payment_reported': 'Pay. rep.',
      'payment_confirmed': 'Pay. conf.',
      'in_production': 'Production',
      'ready_to_ship': 'Ready',
      'shipped': 'Shipped',
      'in_customs': 'Customs',
      'delivered': 'Delivered',
      'cancelled': 'Cancelled',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String orderNext(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'The supplier is preparing the proforma.',
      'proforma_sent': 'Review the proforma and report the deposit payment.',
      'payment_reported': 'The supplier is checking your payment.',
      'payment_confirmed': 'Payment confirmed. Production starts.',
      'in_production': 'In production. The supplier notifies when ready to ship.',
      'ready_to_ship': 'Ready. Loads on the next sailing.',
      'shipped': 'In transit. Confirm receipt when you collect the goods.',
      'in_customs': 'Clearing customs. Confirm receipt when collected.',
      'delivered': 'Delivered.',
      'cancelled': 'Order cancelled.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String orderPaid(String paid, String total) {
    return 'Paid $paid of $total';
  }

  @override
  String get orderItems => 'Products';

  @override
  String get orderPayments => 'Payments';

  @override
  String get orderShipping => 'Shipping';

  @override
  String get orderHistory => 'History';

  @override
  String get vessel => 'Vessel';

  @override
  String get blNumber => 'B/L';

  @override
  String get route => 'Route';

  @override
  String get reportPayment => 'Report payment';

  @override
  String paymentMethod(String method) {
    String _temp0 = intl.Intl.selectLogic(method, {
      'zelle': 'Zelle',
      'usdt': 'USDT',
      'wire': 'Wire transfer',
      'cash_usd': 'Cash USD',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String get paymentMethodLabel => 'Method';

  @override
  String get paymentAmount => 'Amount in USD';

  @override
  String get paymentReference => 'Reference or transaction number';

  @override
  String get paymentReported => 'Payment reported. The supplier will confirm it.';

  @override
  String paymentConfirmedOn(String date) {
    return 'confirmed $date';
  }

  @override
  String get paymentAwaiting => 'awaiting confirmation';

  @override
  String get confirmDelivery => 'Confirm receipt';

  @override
  String get openConversation => 'Open conversation';

  @override
  String get selectOrder => 'Select an order';

  @override
  String get closedLabel => 'closed';

  @override
  String transitDays(int count) {
    return '$count days in transit';
  }

  @override
  String get share => 'Share';

  @override
  String get rfqsTitle => 'Requests for quotation';

  @override
  String get rfqsLead => 'Suppliers cannot message you first: they only answer open requests.';

  @override
  String get rfqNew => 'New request';

  @override
  String rfqQuotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quotes',
      one: '1 quote',
      zero: 'no quotes',
    );
    return '$_temp0';
  }

  @override
  String rfqTarget(String price) {
    return 'target $price';
  }

  @override
  String rfqNeededBy(String date) {
    return 'by $date';
  }

  @override
  String get rfqVerifiedBuyer => 'Verified buyer';

  @override
  String get rfqMine => 'Yours';

  @override
  String rfqExpires(String date) {
    return 'closes $date';
  }

  @override
  String get rfqFilterAll => 'All';

  @override
  String get rfqFilterMine => 'My requests';

  @override
  String get rfqFormTitle => 'What you need';

  @override
  String get rfqFormTitleHint => 'E.g.: Private-label spaghetti 400 g';

  @override
  String get rfqFormDetails => 'Details: size, grade, packing';

  @override
  String get rfqFormQty => 'Quantity';

  @override
  String get rfqFormUnit => 'Unit';

  @override
  String get rfqFormPort => 'Destination port';

  @override
  String get rfqFormTarget => 'Target price USD (optional)';

  @override
  String get rfqPublish => 'Post request';

  @override
  String get rfqPublished => 'Request posted. Verified suppliers can now quote.';

  @override
  String get rfqFormInvalid => 'Enter a title (min. 4 characters) and a quantity above zero.';

  @override
  String get selectRfq => 'Select a request';

  @override
  String get rfqDetails => 'Details';

  @override
  String rfqOriginal(String lang) {
    return 'Posted in $lang';
  }

  @override
  String minutesAgo(int count) {
    return '$count min ago';
  }

  @override
  String hoursAgo(int count) {
    return '$count h ago';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count days ago', one: 'yesterday');
    return '$_temp0';
  }

  @override
  String get justNow => 'now';

  @override
  String durationMinutes(int count) {
    return '~$count min';
  }

  @override
  String durationHours(String count) {
    return '~$count h';
  }

  @override
  String get accountTitle => 'Account';

  @override
  String get companyTitle => 'Company';

  @override
  String get profileTitle => 'User';

  @override
  String roleName(String role) {
    String _temp0 = intl.Intl.selectLogic(role, {
      'buyer': 'Buyer',
      'supplier': 'Supplier',
      'admin': 'Admin',
      'other': '$role',
    });
    return '$_temp0';
  }

  @override
  String get preferencesTitle => 'Preferences';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get defaultPort => 'Default destination port';

  @override
  String get dataSaver => 'Data saver';

  @override
  String get dataSaverBody => 'Small images; photos load when tapped.';

  @override
  String get demoTitle => 'Demo data';

  @override
  String get demoBody => 'This build runs on sample data. The server connection ships in the next delivery.';

  @override
  String get developerTitle => 'Development';

  @override
  String get simulateOffline => 'Simulate offline';

  @override
  String get componentGallery => 'Component gallery';

  @override
  String get signOut => 'Sign out';

  @override
  String ordersSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active orders',
      one: '1 active order',
    );
    return '$_temp0';
  }

  @override
  String get loading => 'Loading…';

  @override
  String get errorTitle => 'Couldn\'t load';

  @override
  String get errorBody => 'Check your connection and try again.';

  @override
  String get errorOffline => 'Offline. Try again when you reconnect.';

  @override
  String get retry => 'Retry';

  @override
  String get offlineBanner => 'Offline · showing saved data';

  @override
  String offlineQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages queued',
      one: '1 message queued',
    );
    return '$_temp0';
  }

  @override
  String get back => 'Back';

  @override
  String get close => 'Close';

  @override
  String get notFound => 'We couldn\'t find this page.';

  @override
  String get goHome => 'Go to market';

  @override
  String get galleryTitle => 'Component gallery';

  @override
  String get galleryButtons => 'Buttons';

  @override
  String get galleryInputs => 'Fields and filters';

  @override
  String get galleryStates => 'States';

  @override
  String get galleryPrice => 'Price and landed cost';

  @override
  String get galleryLogistics => 'Logistics';

  @override
  String get galleryCards => 'Cards';

  @override
  String get galleryChat => 'Conversation';

  @override
  String get galleryOrder => 'Order tracking';

  @override
  String get sampleLabel => 'Label';

  @override
  String get sampleDisabled => 'Disabled';

  @override
  String get sampleOutline => 'Secondary';

  @override
  String get sampleGhost => 'Tertiary';

  @override
  String get sampleDanger => 'Decline';

  @override
  String get menuView => 'View';

  @override
  String get menuGo => 'Go';

  @override
  String get menuSearch => 'Search';

  @override
  String get menuToggleTheme => 'Toggle theme';

  @override
  String rfqQuotesLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'quotes', one: 'quote');
    return '$_temp0';
  }

  @override
  String get menuWindow => 'Window';

  @override
  String get whatsapp => 'WhatsApp';

  @override
  String get factTarget => 'Target price';

  @override
  String get factNeededBy => 'Needed by';

  @override
  String get factExpires => 'Closes';

  @override
  String get emailLabel => 'Email';

  @override
  String get phoneLabel => 'Phone';

  @override
  String get locationLabel => 'Location';

  @override
  String get bdFreightMissing => 'no freight rate; total excludes freight';

  @override
  String lastUpdated(String when) {
    return 'Updated $when';
  }

  @override
  String loadMore(int count) {
    return 'Load $count more';
  }

  @override
  String photoCredit(String author, String license) {
    return 'Photo: $author · $license';
  }

  @override
  String landedRange(String low, String high) {
    return 'between $low and $high';
  }

  @override
  String dutyBasisHs(String prefix) {
    return 'Duty by HS heading $prefix';
  }

  @override
  String dutyBasisChapter(String chapter) {
    return 'Duty by HS chapter $chapter';
  }

  @override
  String get dutyBasisDefault => 'General estimated duty (no data for this code)';

  @override
  String dutyRange(String low, String high) {
    return 'range $low–$high';
  }

  @override
  String confidenceLevel(String level) {
    String _temp0 = intl.Intl.selectLogic(level, {
      'high': 'high confidence',
      'medium': 'medium confidence',
      'low': 'low confidence',
      'other': 'no data',
    });
    return '$_temp0';
  }

  @override
  String freightProxyNote(String asOf) {
    return 'Reference freight ($asOf): no published rates from Türkiye; the actual amount may vary.';
  }

  @override
  String get freightMissingNote => 'No freight rate for this route: the total excludes freight.';

  @override
  String get retrySend => 'Retry';

  @override
  String get moreFromSupplier => 'More from this supplier';

  @override
  String get customerSince => 'Buyer';

  @override
  String get acctEditProfile => 'Edit profile';

  @override
  String get acctFullName => 'Full name';

  @override
  String get acctPhone => 'Phone';

  @override
  String get acctWhatsapp => 'WhatsApp';

  @override
  String get acctPhoneHint => '+58 414 123 4567';

  @override
  String get acctPhoneHelp => 'International format with country code, e.g. +58 414 123 4567.';

  @override
  String acctPhoneProblem(String problem) {
    String _temp0 = intl.Intl.selectLogic(problem, {
      'notInternational': 'Start with + and the country code',
      'badCharacters': 'Use digits, spaces and + only',
      'tooShort': 'Number too short',
      'tooLong': 'Number too long (max 15 digits)',
      'other': 'Invalid number',
    });
    return '$_temp0';
  }

  @override
  String get acctNameRequired => 'Enter your name';

  @override
  String get acctSave => 'Save';

  @override
  String get acctSaved => 'Changes saved';

  @override
  String get acctSyncFailed => 'Could not save to your account; the change applies on this device only.';

  @override
  String get acctSecurity => 'Security';

  @override
  String get acctChangePassword => 'Change password';

  @override
  String get acctNewPassword => 'New password';

  @override
  String get acctRepeatPassword => 'Repeat the password';

  @override
  String get acctPasswordShort => 'At least 8 characters';

  @override
  String get acctPasswordMismatch => 'Passwords do not match';

  @override
  String get acctPasswordChanged => 'Password updated';

  @override
  String get acctShortcuts => 'My lists';

  @override
  String get acctStorage => 'Storage';

  @override
  String get acctImageCache => 'Image cache';

  @override
  String acctImageCacheBody(String size, String limit) {
    return '$size of $limit max; least recently used is removed.';
  }

  @override
  String get acctClearCache => 'Clear cache';

  @override
  String acctCacheCleared(String size) {
    return '$size freed';
  }

  @override
  String get acctAbout => 'About';

  @override
  String acctVersion(String version) {
    return 'Version $version';
  }

  @override
  String get acctDataSaverSynced => 'Also saved to your account.';

  @override
  String get acctWhatsappLabel => 'WhatsApp';

  @override
  String get acctSignOutPendingTitle => 'Sign out?';

  @override
  String acctSignOutPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'There are $count unsent messages on this device. They will be lost if you sign out.',
      one: 'There is 1 unsent message on this device. It will be lost if you sign out.',
    );
    return '$_temp0';
  }

  @override
  String get authSignInTitle => 'Sign in';

  @override
  String get authSignInLead => 'To message suppliers, request quotes and track orders.';

  @override
  String get authEmail => 'Email';

  @override
  String get authPassword => 'Password';

  @override
  String get authPasswordHint => 'At least 8 characters';

  @override
  String get authSignIn => 'Sign in';

  @override
  String get authNoAccount => 'Don\'t have an account?';

  @override
  String get authCreateAccount => 'Create account';

  @override
  String get authHaveAccount => 'Already have an account?';

  @override
  String get authSignUpTitle => 'Create account';

  @override
  String get authSignUpLead => 'One account per company. We ask for company details next.';

  @override
  String get authAccountType => 'Account type';

  @override
  String get authBuyerOption => 'Buyer — Venezuela';

  @override
  String get authBuyerHint => 'I import products from Türkiye';

  @override
  String get authSupplierOption => 'Supplier — Türkiye';

  @override
  String get authSupplierHint => 'I export to Venezuela';

  @override
  String get authOnboardingTitle => 'Complete your registration';

  @override
  String get authOnboardingLead => 'These details appear on your quotes, orders and messages.';

  @override
  String get authFullName => 'Full name';

  @override
  String get authCompanyName => 'Company name';

  @override
  String get authState => 'State';

  @override
  String get authProvince => 'Province (il)';

  @override
  String get authCity => 'City';

  @override
  String get authPhone => 'Phone / WhatsApp';

  @override
  String get authFinish => 'Save and continue';

  @override
  String get authRequiredTitle => 'Sign in to continue';

  @override
  String get authBrowse => 'Keep browsing the market';

  @override
  String get authInvalidForm => 'Check the email and password (at least 6 characters).';

  @override
  String get authOnboardingInvalid => 'Enter your name and company (at least 2 characters).';

  @override
  String get authDemoAccounts => 'Test accounts';

  @override
  String authSignedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get authMarketToday => 'In the market today';

  @override
  String get authSignUpInvalidForm => 'Check the email and password (at least 8 characters).';

  @override
  String get netRestored => 'Back online';

  @override
  String netSending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sending $count messages…',
      one: 'Sending 1 message…',
    );
    return '$_temp0';
  }

  @override
  String netSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages sent',
      one: '1 message sent',
    );
    return '$_temp0';
  }

  @override
  String get errOffline => 'Offline. Will retry when back online.';

  @override
  String get errTimeout => 'The server took too long to respond.';

  @override
  String get errRateLimited => 'Too many requests in a row. Please wait a moment.';

  @override
  String get errNotAuthenticated => 'Sign in to continue.';

  @override
  String get errNotOnboarded => 'Complete your registration to continue.';

  @override
  String get errForbidden => 'Your account is not allowed to do this.';

  @override
  String get errInvalidCredentials => 'Wrong email or password.';

  @override
  String get errEmailTaken => 'An account with that email already exists.';

  @override
  String get errWeakPassword => 'The password must have at least 6 characters.';

  @override
  String get errInvalidEmail => 'Check the email address.';

  @override
  String get errAlreadyOnboarded => 'This account is already registered with another type.';

  @override
  String get errInvalidTransition => 'This step is no longer available; the status changed.';

  @override
  String get errQuoteExpired => 'The quote has expired.';

  @override
  String get errRfqClosed => 'The request is no longer open.';

  @override
  String get errOrderNotPayable => 'The order cannot take payments in this status.';

  @override
  String get errNoPrice => 'The product has no prices.';

  @override
  String get errInvalidInput => 'Check the data you entered.';

  @override
  String get errNotFound => 'We couldn\'t find it.';

  @override
  String get errTranslationUnavailable => 'Translation unavailable.';

  @override
  String get errUnknown => 'Something went wrong. Try again.';

  @override
  String get errFileTooLarge => 'The file is over 25 MB. Reduce it or send a lighter PDF.';

  @override
  String get errUnsupportedFile => 'Unsupported format. Use PDF, JPG, PNG or WebP.';

  @override
  String get errUploadFailed => 'The file could not be uploaded. Try again.';

  @override
  String get errOrderNotDelivered => 'Only a delivered order can be rated.';

  @override
  String get errAlreadyReviewed => 'This order has already been rated.';

  @override
  String get errAlreadyRequested =>
      'Your verification request is already in progress or the company is already verified.';

  @override
  String get errMissingCompanyDetails =>
      'Fill in the legal name and tax number (in the web panel) before requesting verification.';

  @override
  String get errSamePassword => 'The new password must be different from the current one.';

  @override
  String get favTitle => 'Saved products';

  @override
  String get favAdd => 'Save to favorites';

  @override
  String get favRemove => 'Remove from favorites';

  @override
  String favCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saved products',
      one: '1 saved product',
    );
    return '$_temp0';
  }

  @override
  String get favEmpty => 'No saved products yet';

  @override
  String get favEmptyBody => 'Tap the bookmark on a product to save it here and compare later.';

  @override
  String get favGoMarket => 'Go to the market';

  @override
  String get favFailed => 'Could not update your favorites.';

  @override
  String bdFreightMixed(int count, String cbm) {
    return '$count × full 40HC + $cbm LCL';
  }

  @override
  String get bdFreightEstimate => 'Estimated freight; shipping is arranged by buyer and supplier.';

  @override
  String get notifTitle => 'Notifications';

  @override
  String notifBellUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notifications, $count unread',
      one: 'Notifications, 1 unread',
    );
    return '$_temp0';
  }

  @override
  String get notifMarkAll => 'Mark all as read';

  @override
  String get notifEmpty => 'No notifications';

  @override
  String get notifEmptyBody => 'Quotes, order status changes, payments and company verification show up here.';

  @override
  String get notifClose => 'Close notifications';

  @override
  String get notifSupplierWord => 'a supplier';

  @override
  String get notifBuyerWord => 'a buyer';

  @override
  String notifQuoteReceivedTitle(String who) {
    return 'New quote from $who';
  }

  @override
  String notifRfqQuoteTitle(String who) {
    return '$who quoted your request';
  }

  @override
  String notifQuoteAcceptedTitle(String who) {
    return '$who accepted your quote';
  }

  @override
  String notifQuoteDeclinedTitle(String who) {
    return '$who declined your quote';
  }

  @override
  String notifOrderStatusTitle(String number, String status) {
    return 'Order $number: $status';
  }

  @override
  String notifOrderStatusNoNumber(String status) {
    return 'Your order: $status';
  }

  @override
  String notifOrderUpdated(String number) {
    return 'Order $number updated';
  }

  @override
  String get notifOrderUpdatedPlain => 'Your order was updated';

  @override
  String notifPaymentReported(String amount) {
    return 'Payment reported: $amount';
  }

  @override
  String get notifPaymentReportedPlain => 'Payment reported';

  @override
  String notifPaymentConfirmed(String amount) {
    return 'Payment confirmed: $amount';
  }

  @override
  String get notifPaymentConfirmedPlain => 'Payment confirmed';

  @override
  String get notifVerificationVerified => 'Your company was verified';

  @override
  String get notifVerificationRejected => 'Verification rejected';

  @override
  String get notifVerificationPending => 'Verification under review';

  @override
  String get notifVerificationOther => 'Verification status updated';

  @override
  String get notifUnknownTitle => 'New notification';

  @override
  String notifTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String notifRfqRef(String title) {
    return 'Request: $title';
  }

  @override
  String notifOrderRef(String number) {
    return 'Order $number';
  }

  @override
  String notifNote(String note) {
    return 'Note: $note';
  }

  @override
  String get notifOpenFailed => 'Could not mark as read. Try again.';

  @override
  String get orderFlowNeedsYou => 'Waiting for you';

  @override
  String get orderFlowOthers => 'Other orders';

  @override
  String orderFlowNextSupplier(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'confirmed': 'Send the proforma so the buyer can pay the advance.',
      'proforma_sent': 'Waiting for the buyer\'s payment.',
      'payment_reported': 'The buyer reported a payment: check and confirm it.',
      'payment_confirmed': 'Payment confirmed. Start production.',
      'in_production': 'In production. Mark it when ready to ship.',
      'ready_to_ship': 'Record the shipment: vessel, B/L and document.',
      'shipped': 'In transit. Mark it when it reaches customs.',
      'in_customs': 'In customs. The buyer confirms receipt.',
      'delivered': 'Delivered.',
      'cancelled': 'Order cancelled.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get orderFlowSendProforma => 'Send proforma';

  @override
  String get orderFlowConfirmPayment => 'Confirm payment';

  @override
  String get orderFlowStartProduction => 'Start production';

  @override
  String get orderFlowReadyToShip => 'Ready to ship';

  @override
  String get orderFlowMarkShipped => 'Record shipment';

  @override
  String get orderFlowMarkCustoms => 'Arrived at customs';

  @override
  String get orderFlowReportMore => 'Report another payment';

  @override
  String get orderFlowReview => 'Rate the supplier';

  @override
  String get orderFlowCancel => 'Cancel order';

  @override
  String orderFlowCancelTitle(String number) {
    return 'Cancel order $number?';
  }

  @override
  String get orderFlowCancelBody => 'Only possible before shipment. The other party will see the reason.';

  @override
  String get orderFlowCancelReason => 'Reason (required)';

  @override
  String get orderFlowCancelReasonRequired => 'Write the reason for cancelling.';

  @override
  String orderFlowCancelledNote(String note) {
    return 'Reason: $note';
  }

  @override
  String orderFlowAdvanceBody(String status) {
    return 'The order moves to “$status”. The other party is notified.';
  }

  @override
  String get orderFlowUpdated => 'Order updated.';

  @override
  String get orderFlowNote => 'Note (optional)';

  @override
  String get orderFlowDocProforma => 'Proforma (PDF or image)';

  @override
  String get orderFlowDocProof => 'Payment receipt (optional)';

  @override
  String get orderFlowDocShipping => 'B/L or shipping document (optional)';

  @override
  String get orderFlowDocRequired => 'Attach the proforma.';

  @override
  String get orderFlowShipRequired => 'Enter the vessel and B/L number.';

  @override
  String get orderFlowVessel => 'Vessel';

  @override
  String get orderFlowBl => 'B/L number';

  @override
  String get orderFlowPick => 'Choose file';

  @override
  String get orderFlowReplace => 'Change';

  @override
  String get orderFlowFileHint => 'PDF, JPG, PNG or WebP · up to 25 MB. Photos are reduced to 1600 px.';

  @override
  String orderFlowUploading(String pct) {
    return 'Uploading… $pct';
  }

  @override
  String get orderFlowRetry => 'Retry';

  @override
  String orderFlowBalance(String amount) {
    return 'Balance $amount';
  }

  @override
  String orderFlowConfirmPaymentTitle(String amount) {
    return 'Confirm the payment of $amount?';
  }

  @override
  String get orderFlowConfirmPaymentBody => 'Confirm only if the money is already in your account.';

  @override
  String get orderFlowPaymentConfirmed => 'Payment confirmed.';

  @override
  String get orderFlowViewProof => 'View receipt';

  @override
  String get orderFlowDocuments => 'Documents';

  @override
  String get orderFlowNoDocuments => 'No documents yet.';

  @override
  String orderFlowDocKind(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'proforma_sent': 'Proforma',
      'payment_reported': 'Payment receipt',
      'shipped': 'Shipping document',
      'other': 'Document',
    });
    return '$_temp0';
  }

  @override
  String get orderFlowOpen => 'Open';

  @override
  String get orderFlowDocOpenFailed => 'The document could not be opened.';

  @override
  String get orderFlowRating => 'Rating';

  @override
  String get orderFlowRatingRequired => 'Choose 1 to 5 stars.';

  @override
  String orderFlowStars(int n) {
    return '$n of 5';
  }

  @override
  String get orderFlowComment => 'Comment (optional)';

  @override
  String get orderFlowSendReview => 'Send rating';

  @override
  String orderFlowReviewed(int n) {
    return 'Your rating: $n of 5';
  }

  @override
  String get productSampleRequest => 'Request a sample';

  @override
  String productSampleDraft(String product) {
    return 'I would like to request a sample of $product. What does the sample cost, what is the shipping cost to Venezuela, and how long would it take?';
  }

  @override
  String get quoteFormTitle => 'New quote';

  @override
  String get quoteFormSend => 'Send quote';

  @override
  String get quoteFormSent => 'Quote sent.';

  @override
  String get quoteFormItems => 'Products and lines';

  @override
  String get quoteFormAddLine => 'Add line';

  @override
  String get quoteFormFreeLine => 'Free line';

  @override
  String get quoteFormRemoveLine => 'Remove line';

  @override
  String get quoteFormUnit => 'Unit';

  @override
  String get quoteFormCbm => 'm³';

  @override
  String get quoteFormNoProducts => 'You have no products yet; use free lines.';

  @override
  String quoteFormUseTier(String price) {
    return 'Use tier price $price';
  }

  @override
  String quoteFormBelowMoq(String moq) {
    return 'Below minimum ($moq)';
  }

  @override
  String get quoteFormTerms => 'Terms';

  @override
  String get quoteFormIncoterm => 'Incoterm';

  @override
  String get quoteFormOrigin => 'Port of loading';

  @override
  String get quoteFormDest => 'Destination port';

  @override
  String get quoteFormFreight => 'Ocean freight USD';

  @override
  String get quoteFormLead => 'Production (days)';

  @override
  String get quoteFormValidDays => 'Valid for (days)';

  @override
  String quoteFormValidUntil(String date) {
    return 'until $date';
  }

  @override
  String get quoteFormPayment => 'Payment terms';

  @override
  String get quoteFormPaymentOther => 'Write the payment terms';

  @override
  String quoteFormPreset(String key) {
    String _temp0 = intl.Intl.selectLogic(key, {
      'adv30bl70': '30% advance, 70% against B/L copy',
      'adv50': '50% advance, 50% before shipment',
      'adv100': '100% in advance',
      'lc': 'Letter of credit at sight',
      'cad': 'Cash against documents (CAD)',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String get quoteFormNotes => 'Notes for the buyer';

  @override
  String get quoteFormLinkRfq => 'Linked request';

  @override
  String get quoteFormNoRfq => 'Not linked';

  @override
  String quoteFormRfqAsked(String qty, String port) {
    return 'Asked $qty · $port';
  }

  @override
  String quoteFormFill(String pct) {
    return '$pct of a 40HC';
  }

  @override
  String get quoteFormErrNoItems => 'Add at least one line.';

  @override
  String quoteFormErrLine(int line) {
    return 'Check line $line: description, quantity and price.';
  }

  @override
  String get quoteFormErrFreight => 'Enter the freight for CFR/CIF.';

  @override
  String get quoteFormErrDest => 'Choose the destination port.';

  @override
  String get quoteFormErrValid => 'Validity cannot be before today.';

  @override
  String get quoteFormErrLead => 'Enter production days.';

  @override
  String get quoteFormErrPayment => 'Enter the payment terms.';

  @override
  String get quoteFlowFreight => 'Freight';

  @override
  String get quoteFlowWithdraw => 'Withdraw quote';

  @override
  String quoteFlowWithdrawTitle(String number) {
    return 'Withdraw quote $number?';
  }

  @override
  String get quoteFlowWithdrawBody => 'The buyer will see it was withdrawn. You can send another later.';

  @override
  String quoteFlowSysWithdrawn(String number) {
    return 'Quote $number withdrawn';
  }

  @override
  String get rfqFlowQuote => 'Quote';

  @override
  String get rfqFlowQuoteAgain => 'Send another quote';

  @override
  String get rfqFlowQuoted => 'Quoted';

  @override
  String get rfqFlowQuotedHint => 'You already quoted this request.';

  @override
  String get rfqFlowCardTitle => 'Request for quotation';

  @override
  String get rfqsEmptyTitle => 'No open requests';

  @override
  String get rfqFormNumberInvalid => 'Check the numbers: point for decimals (2.5) and comma for thousands (1,000).';

  @override
  String rfqStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'open': 'Open',
      'awarded': 'Awarded',
      'closed': 'Closed',
      'expired': 'Expired',
      'other': '$status',
    });
    return '$_temp0';
  }

  @override
  String get errAmountOverBalance => 'The amount exceeds the outstanding balance by more than 10%.';

  @override
  String get errFreightNotAllowed => 'With FOB or EXW the buyer pays freight: leave freight empty.';

  @override
  String get errReauthNeeded => 'For security, sign out and sign in again, then change your password.';

  @override
  String get navMyProducts => 'My products';

  @override
  String get supplierStatusActive => 'Published';

  @override
  String get supplierStatusPaused => 'Paused';

  @override
  String get supplierStatusDraft => 'Draft';

  @override
  String get supplierOpenWebPanel => 'Open web panel';

  @override
  String get supplierWebPanelProducts => 'New products, photos and texts are entered in the web panel.';

  @override
  String get supplierWebPanelCompany => 'Company details, logo and cover are edited in the web panel.';

  @override
  String get supplierTierQtyInvalid => 'Invalid quantity';

  @override
  String get supplierTierPriceInvalid => 'Invalid price';

  @override
  String get supplierTierOrderQty => 'Quantity must be higher than the previous tier';

  @override
  String get supplierTierOrderPrice => 'Price must be lower than the previous tier';

  @override
  String get supplierTierFirstMoq => 'The first tier must start at the minimum order';

  @override
  String supplierTierQtyHint(String unit) {
    return 'From ($unit)';
  }

  @override
  String get supplierTierPriceHint => 'USD / unit';

  @override
  String get supplierTierRemove => 'Remove tier';

  @override
  String supplierMoqLabel(String unit) {
    return 'Minimum order ($unit)';
  }

  @override
  String get supplierMoqInvalid => 'Enter a quantity above 0';

  @override
  String get supplierLeadTimeLabel => 'Lead time (days)';

  @override
  String get supplierLeadTimeInvalid => 'Whole days between 0 and 365';

  @override
  String get supplierTiersTitle => 'Price by quantity (FOB)';

  @override
  String get supplierTiersHint => 'Rising quantity, falling price. The first tier is the minimum order.';

  @override
  String get supplierTierQtyCol => 'From';

  @override
  String get supplierTierPriceCol => 'FOB USD / unit';

  @override
  String get supplierTierNeedOne => 'Add at least one price tier';

  @override
  String supplierTierTooMany(int count) {
    return 'Up to $count tiers';
  }

  @override
  String get supplierTierAdd => 'Add tier';

  @override
  String supplierTierCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tiers',
      one: '1 tier',
      zero: 'no prices',
    );
    return '$_temp0';
  }

  @override
  String get supplierNotSavedKept => 'Your changes are still in the form.';

  @override
  String get supplierSaved => 'Saved';

  @override
  String get supplierUnsaved => 'Unsaved changes';

  @override
  String get supplierSaveTerms => 'Save prices';

  @override
  String get supplierDiscardTitle => 'Discard changes?';

  @override
  String get supplierDiscardBody => 'The edited prices and lead times were not saved.';

  @override
  String get supplierDiscard => 'Discard';

  @override
  String get supplierChangedActive => 'Product published: it now appears in the market.';

  @override
  String get supplierChangedPaused => 'Product paused: it no longer appears in the market.';

  @override
  String get supplierChangedDraft => 'Product moved to draft.';

  @override
  String get supplierEditTerms => 'Edit prices and lead time';

  @override
  String get supplierActionPause => 'Pause';

  @override
  String get supplierActionPublish => 'Publish';

  @override
  String get supplierViewInMarket => 'View in market';

  @override
  String get supplierSearchHint => 'Search by title or HS code';

  @override
  String get supplierClearSearch => 'Clear search';

  @override
  String get supplierFilterAll => 'All';

  @override
  String get supplierEmptyTitle => 'You have no products yet';

  @override
  String get supplierEmptyBody => 'Add the first one in the web panel; here you can publish, pause and adjust prices.';

  @override
  String get supplierEmptyFilter => 'No product matches the filter';

  @override
  String get supplierCompanyProfile => 'Company profile';

  @override
  String get supplierWarnNoPrice => 'No prices';

  @override
  String get supplierWarnNoPacking => 'No packing: no freight';

  @override
  String supplierWarnMissingLangs(String langs) {
    return 'Missing $langs';
  }

  @override
  String supplierChangeStatus(String status) {
    return 'Status: $status. Change';
  }

  @override
  String get supplierColProduct => 'Product';

  @override
  String get supplierColStatus => 'Status';

  @override
  String get supplierColMoq => 'Min. order';

  @override
  String get supplierColFob => 'FOB (MOQ → best)';

  @override
  String get supplierColLead => 'Lead';

  @override
  String get supplierFobPort => 'Port of loading';

  @override
  String get supplierHsCode => 'HS code';

  @override
  String get supplierPacking => 'Packing (units/carton · m³)';

  @override
  String get supplierUpdated => 'Updated';

  @override
  String get supplierOverviewTitle => 'Your catalogue';

  @override
  String get supplierOverviewBody => 'Pick a product to adjust minimum order, lead time and volume prices.';

  @override
  String get supplierOverviewMissingLangs => 'Translation pending';

  @override
  String get supplierOverviewKeys => 'Keyboard: ↑ ↓ to pick · right-click for more · Esc closes';

  @override
  String get supplierStorefront => 'Supplier storefront';

  @override
  String get supplierFactExportSince => 'Exports since';

  @override
  String get supplierFactFounded => 'Founded';

  @override
  String get supplierFactEmployees => 'Employees';

  @override
  String get supplierFactPort => 'Main port';

  @override
  String get supplierFactProducts => 'Published products';

  @override
  String get supplierFactLead => 'Shortest lead time';

  @override
  String supplierAboutOriginal(String lang) {
    return 'Original text in $lang; not translated.';
  }

  @override
  String get supplierContact => 'Contact';

  @override
  String get supplierReviewsTitle => 'Reviews';

  @override
  String get supplierReviewsEmpty => 'Only buyers with a delivered order can review. No reviews yet.';

  @override
  String get supplierProductsTitle => 'Products';

  @override
  String get supplierProductsEmpty => 'This supplier has no published products.';

  @override
  String get supplierPublicSection => 'Public details';

  @override
  String get supplierPublicHint => 'Shown on your storefront.';

  @override
  String get supplierFieldName => 'Trade name';

  @override
  String get supplierFieldPlace => 'Location';

  @override
  String get supplierFieldCerts => 'Certificates';

  @override
  String get supplierFieldWebsite => 'Website';

  @override
  String get supplierFieldAbout => 'About the company';

  @override
  String get supplierSeeStorefront => 'See my storefront';

  @override
  String get supplierPrivateSection => 'Tax details';

  @override
  String get supplierPrivateHint => 'Not public: only you and the verification team see it.';

  @override
  String get supplierFieldLegalName => 'Legal name';

  @override
  String get supplierFieldTaxIdTr => 'Tax number (VKN)';

  @override
  String get supplierFieldTaxIdVe => 'RIF';

  @override
  String get supplierFieldAddress => 'Registered address';

  @override
  String get supplierVerifTitle => 'Verification';

  @override
  String get supplierVerifVerified => 'Company verified: your storefront shows the badge.';

  @override
  String supplierVerifPending(String date) {
    return 'Request sent on $date. The team is checking legal name and tax number.';
  }

  @override
  String get supplierVerifRejected => 'Verification was rejected. Correct the details and request it again.';

  @override
  String get supplierVerifNone => 'Not verified. Buyers see the verification badge on your storefront and products.';

  @override
  String supplierVerifAdminNote(String note) {
    return 'Reason: $note';
  }

  @override
  String get supplierVerifNoteLabel => 'Note for the team (optional)';

  @override
  String get supplierVerifNoteHint => 'E.g. trade registry sent by email';

  @override
  String get supplierVerifRequest => 'Request verification';
}
