/// Tedarikçi kataloğu ("Ürünlerim"), şirket profili ve halka açık vitrin deposu.
///
/// Yazma: `products` (status, moq, lead_time_days) ve `price_tiers` tablolarına
/// doğrudan (RLS: kendi şirketi); doğrulama isteği RPC `request_verification`.
/// Yeni ürün, görsel ve şirket profili düzenleme web panelindedir.
///
/// Uygulamalar: `supabase/supabase_catalog_admin.dart` (SupabaseBackend'in
/// parçası) ve `fixture/fixture_catalog_admin.dart`. Sağlayıcı:
/// `catalogAdminRepositoryProvider` (`state/providers.dart`).
library;

import '../domain/catalog_admin.dart';

abstract interface class CatalogAdminRepository {
  /// Oturumdaki tedarikçinin bütün ürünleri (her durumda), son güncellenen önce.
  Stream<List<MyProduct>> watchMyProducts();

  /// MOQ, termin ve kademeler. Kademeler kümeye eşitlenir (önce upsert, sonra
  /// kümede olmayanlar silinir: ürün bir an bile kademesiz kalmaz).
  Future<void> updateProductTerms(String id, ProductTerms terms);

  /// Durum değişimi. `active` için en az bir kademe gerekir (`no_price`).
  Future<void> setProductStatus(String id, ProductStatus status);

  /// Oturumdaki şirket (`companies` + `company_private`).
  Future<CompanyProfile> myCompany();

  /// RPC `request_verification(p_note)`.
  Future<void> requestVerification({String? note});

  /// Görünüm `supplier_directory` tek satır; yoksa null.
  Future<SupplierProfile?> supplierBySlug(String slug);

  /// Görünüm `supplier_reviews`, yeniden eskiye.
  Future<List<SupplierReview>> supplierReviews(String companyId, {int limit = 20});
}
