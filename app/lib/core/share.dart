import 'package:url_launcher/url_launcher.dart';

import '../config/brand.dart';

/// WhatsApp paylaşımı (BRIEF §1.8): `wa.me` bağlantısı; uygulama kuruluysa
/// WhatsApp, değilse tarayıcı açılır.
Future<bool> shareOnWhatsApp(String text) {
  final uri = Uri.https('wa.me', '/', {'text': text});
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Web'deki karşılık sayfa (paylaşım bağlantıları için).
String webUrl(String lang, String path) => '${Brand.webBaseUrl}/$lang$path';
