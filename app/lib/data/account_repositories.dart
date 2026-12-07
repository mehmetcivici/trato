/// Bildirim, hesap ayarı ve favori depoları (Backend arayüzüne eklenir).
///
/// Yazma yolları BRIEF §2.2'ye göre: `profiles` (ad, telefon, whatsapp, locale,
/// data_saver), `favorites` ve `notifications.read_at` doğrudan tablodan
/// yazılabilir; şifre Auth'tan değişir. RPC yoktur.
library;

import '../domain/models.dart';
import '../domain/notifications.dart';

abstract interface class NotificationRepository {
  /// Oturumdaki kullanıcının en yeni bildirimleri (en yeni önce); Realtime
  /// `notifications`. Oturum yoksa boş liste.
  Stream<List<AppNotification>> watchNotifications();

  /// `notifications.read_at` yazar (yalnız okunmamışı).
  Future<void> markNotificationRead(String id);

  /// Bütün okunmamışları okundu yapar.
  Future<void> markAllNotificationsRead();

  /// Aşağı çek-yenile: listeyi ve `my_context` sayaçlarını yeniden okur.
  Future<void> reloadNotifications();
}

abstract interface class AccountRepository {
  /// `profiles` satırını günceller (`full_name`, `phone`, `whatsapp`).
  /// Telefon alanları [checkPhone] ile normalleştirilmiş gelir; boş → null.
  Future<void> updateProfile({required String fullName, String? phone, String? whatsapp});

  /// `profiles.locale` (es/tr/en).
  Future<void> saveLocale(String code);

  /// `profiles.data_saver`.
  Future<void> saveDataSaver(bool value);

  /// Auth: yeni şifre. Zayıfsa `RepoException('weak_password')`.
  Future<void> changePassword(String newPassword);

  /// Uygulama ön plana döndü: oturumu yeniler (süresi dolmak üzereyse),
  /// bağlam sayaçlarını ve canlı listeleri tazeler, çevrimdışıysa yoklar.
  Future<void> onResume();
}

abstract interface class FavoritesRepository {
  /// Kaydedilmiş ürün kimlikleri; oturum yoksa boş küme.
  Stream<Set<String>> watchFavoriteIds();

  /// `favorites` tablosuna ekler/siler. Oturum yoksa `not_authenticated`.
  Future<void> setFavorite(String productId, bool on);

  /// Favori ürünler, ürün kartı biçiminde (`list_products(p_ids)`), en son
  /// eklenen önce.
  Future<List<ProductListItem>> favoriteProducts({required String destPort});
}
