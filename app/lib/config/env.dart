import 'brand.dart';

/// Derleme zamanı yapılandırması (`--dart-define`). Yerel geliştirme için
/// hazır değerler: `tool/run_local.sh`.
///
/// ```
/// flutter run -d macos \
///   --dart-define=SUPABASE_URL=http://127.0.0.1:59321 \
///   --dart-define=SUPABASE_ANON_KEY=sb_publishable_… \
///   --dart-define=WEB_BASE_URL=http://127.0.0.1:3100
/// ```
///
/// Android emülatöründe makinenin 127.0.0.1'i `10.0.2.2`'dir:
/// `SUPABASE_URL=http://10.0.2.2:59321`, `WEB_BASE_URL=http://10.0.2.2:3100`
/// (yerel http için Android'de `usesCleartextTraffic` de gerekir; bkz.
/// docs/status/app.md). iOS simülatörü ve macOS 127.0.0.1'i doğrudan görür.
///
/// `SUPABASE_URL` ya da anahtar boşsa uygulama sabit veriyle (demo) açılır.
abstract final class Env {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Publishable (anon) anahtar; gizli değildir, RLS korur.
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Web uygulaması: çeviri ucu `POST /api/translate` ve paylaşım bağlantıları.
  static const String webBaseUrl = Brand.webBaseUrl;

  static bool get hasSupabase => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Sürüm gösterimi (Hesap › Hakkında). Paket eklemeden okunamadığı için
  /// derlemede verilir: `--dart-define=APP_VERSION=0.1.0+1` (pubspec `version`).
  static const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.1.0+1');
}
