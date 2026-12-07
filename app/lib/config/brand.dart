/// Marka adı uygulamada YALNIZ burada yazılır (docs/BRIEF.md §1).
///
/// İstisnalar platform dosyalarıdır (Android `android:label`, iOS
/// `CFBundleDisplayName`, macOS `PRODUCT_NAME`, Windows pencere başlığı):
/// işletim sistemi bunları Dart kodundan okuyamaz. Ad değişirse şunlar da
/// güncellenir: android/app/src/main/AndroidManifest.xml (android:label),
/// ios/Runner/Info.plist (CFBundleDisplayName, CFBundleName),
/// macos/Runner/Configs/AppInfo.xcconfig (PRODUCT_NAME),
/// windows/runner/main.cpp (pencere başlığı), windows/runner/Runner.rc.
abstract final class Brand {
  /// Logo kelime işareti (küçük harf, Archivo wdth 112 / 700).
  static const String wordmark = 'trato';

  /// Pencere başlığı, paylaşım metinleri, "Acerca de" vb.
  static const String displayName = 'Trato';

  /// Halka açık web adresi; ürün paylaşım bağlantıları buna göre
  /// kurulur. Derlemede `--dart-define=WEB_BASE_URL=https://…` ile verilir.
  static const String webBaseUrl = String.fromEnvironment('WEB_BASE_URL', defaultValue: 'http://127.0.0.1:3100');
}
