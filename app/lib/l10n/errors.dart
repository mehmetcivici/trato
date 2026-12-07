import '../data/repositories.dart';
import 'gen/app_localizations.dart';

/// Hata kodu → kullanıcı mesajı: TEK YER.
///
/// Kodlar arka ucun `error.message` makine kodlarıdır (docs/status/backend.md
/// "RPC hata kodları") + istemcinin kendi kodları (`offline`, `timeout`,
/// `invalid_credentials`, `email_taken`, `weak_password`, `invalid_email`,
/// `translation_unavailable`, `unknown`). Yeni kod eklerken yalnız burayı ve
/// `lib/l10n/parts/errors.*.arb`'yi güncelleyin.
String describeError(L10n l, Object error) {
  final code = error is RepoException ? error.code : 'unknown';
  // Arka uç doğrulama hatası `details`'ta alanı/değeri taşıyabilir (20261206000004).
  final detail = error is RepoException ? (error.message ?? '').trim() : '';
  if (detail.isNotEmpty) {
    final specific = switch ((code, detail)) {
      ('invalid_input', 'amount_usd') => l.errAmountOverBalance,
      ('invalid_input', 'freight_usd') => l.errFreightNotAllowed,
      _ => null,
    };
    if (specific != null) return specific;
  }
  return switch (code) {
    'offline' => l.errOffline,
    'timeout' => l.errTimeout,
    'rate_limited' => l.errRateLimited,
    'not_authenticated' => l.errNotAuthenticated,
    'not_onboarded' => l.errNotOnboarded,
    'not_buyer' ||
    'not_supplier' ||
    'not_participant' ||
    'not_admin' ||
    'product_not_owned' ||
    'forbidden' => l.errForbidden,
    'invalid_credentials' => l.errInvalidCredentials,
    'email_taken' => l.errEmailTaken,
    'weak_password' => l.errWeakPassword,
    'same_password' => l.errSamePassword,
    'reauthentication_needed' => l.errReauthNeeded,
    'invalid_email' => l.errInvalidEmail,
    'already_onboarded' => l.errAlreadyOnboarded,
    'invalid_transition' || 'invalid_status' || 'quote_not_open' => l.errInvalidTransition,
    'quote_expired' => l.errQuoteExpired,
    'rfq_closed' => l.errRfqClosed,
    'order_not_payable' || 'payment_already_confirmed' => l.errOrderNotPayable,
    'no_price' => l.errNoPrice,
    'already_requested' => l.errAlreadyRequested,
    'missing_company_details' => l.errMissingCompanyDetails,
    'product_not_found' ||
    'rfq_not_found' ||
    'supplier_not_found' ||
    'company_not_found' ||
    'not_found' => l.errNotFound,
    'translation_unavailable' => l.errTranslationUnavailable,
    'invalid_role' ||
    'invalid_locale' ||
    'invalid_company_name' ||
    'empty_message' ||
    'body_too_long' ||
    'invalid_kind' ||
    'invalid_attachment' ||
    'empty_quote' ||
    'invalid_item' ||
    'invalid_valid_until' ||
    'invalid_input' ||
    'invalid_port' ||
    'invalid_qty' ||
    'invalid_sort' ||
    'invalid_amount' ||
    'invalid_cbm' ||
    'invalid_rating' => l.errInvalidInput,
    // app-orders: sipariş belgesi yükleme (istemci kodları) ve değerlendirme.
    'file_too_large' => l.errFileTooLarge,
    'unsupported_file' => l.errUnsupportedFile,
    'upload_failed' => l.errUploadFailed,
    'order_not_delivered' => l.errOrderNotDelivered,
    'already_reviewed' => l.errAlreadyReviewed,
    _ => l.errUnknown,
  };
}

/// Ağ/kuyruk açısından geçici mi (yeniden denenmeli mi).
bool isTransient(Object error) =>
    error is RepoException && const {'offline', 'timeout', 'rate_limited'}.contains(error.code);
