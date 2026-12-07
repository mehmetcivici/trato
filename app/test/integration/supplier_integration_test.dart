@Tags(['integration'])
library;

// Tedarikçi kataloğu — gerçek yerel arka uca (supabase start, 593xx) karşı.
//
//   flutter test --tags integration --dart-define=INTEGRATION=true test/integration/supplier_integration_test.dart
//
// Benzersiz iki tedarikçi açılır; test ürünü sonunda silinir. Demo verisine yazılmaz.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trato/core/ids.dart';
import 'package:trato/data/json_cache.dart';
import 'package:trato/data/outbox.dart';
import 'package:trato/data/repositories.dart';
import 'package:trato/data/supabase/supabase_backend.dart';
import 'package:trato/domain/catalog_admin.dart';
import 'package:trato/domain/models.dart';

const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://127.0.0.1:59321');
const _key = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH',
);
const _enabled = bool.fromEnvironment('INTEGRATION');

final _run = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
final _backends = <SupabaseBackend>[];
late JsonCache _cache;
bool _up = false;

SupabaseClient _client() => SupabaseClient(
  _url,
  _key,
  authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
);

Future<SupabaseBackend> _supplier(String tag) async {
  final b = SupabaseBackend(
    client: _client(),
    cache: _cache,
    outboxStore: MemoryOutboxStore(),
    webBaseUrl: 'http://127.0.0.1:3100',
    timeout: const Duration(seconds: 20),
  );
  _backends.add(b);
  await b.signUp(email: 'it-$_run-sup$tag@trato.test', password: 'Prueba2026!');
  await b.completeOnboarding(
    role: AccountRole.supplier,
    fullName: 'Proveedor $tag $_run',
    companyName: 'Catalogo IT $tag $_run',
    region: 'Mersin',
    city: 'Tarsus',
    locale: 'tr',
  );
  return b;
}

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    _cache = JsonCache(await SharedPreferences.getInstance());
    if (!_enabled) return;
    try {
      final s = await Socket.connect('127.0.0.1', Uri.parse(_url).port, timeout: const Duration(seconds: 2));
      s.destroy();
      _up = true;
    } catch (_) {}
  });

  tearDownAll(() async {
    for (final b in _backends) {
      await b.dispose();
    }
  });

  test('fiyat güncelle → anonimde yeni fiyat; duraklat → anonimde yok; RLS; doğrulama isteği', () async {
    if (!_enabled || !_up) {
      markTestSkipped('INTEGRATION=true değil ya da yerel Supabase kapalı');
      return;
    }
    final a = await _supplier('a');
    final admin = SupabaseCatalogAdmin(a);
    final anon = _client();

    // Kurulum: ürün (yeni ürün formu web panelinde; test tabloya doğrudan yazar, RLS: kendi şirketi).
    final cat = await anon.from('categories').select('id').limit(1).single();
    final id = uuidV4();
    final slug = 'it-termo-$_run';
    await a.client.from('products').insert({
      'id': id,
      'company_id': a.context.account!.companyId,
      'category_id': cat['id'],
      'slug': slug,
      'title': {'tr': 'IT termos $_run', 'es': 'Termo IT $_run'},
      'hs_code': '961700',
      'moq': 500,
      'fob_port': 'TRMER',
      'lead_time_days': 25,
      'units_per_carton': 24,
      'carton_cbm': 0.085,
      'carton_kg': 11.5,
      'status': 'active',
    });
    await a.client.from('price_tiers').insert([
      {'product_id': id, 'min_qty': 500, 'unit_price_usd': 4.10},
      {'product_id': id, 'min_qty': 1000, 'unit_price_usd': 3.85},
    ]);
    try {
      // 1) Ürünlerim listesinde (canlı akış).
      final mine = await admin.watchMyProducts().firstWhere((l) => l.any((p) => p.id == id));
      expect(mine.firstWhere((p) => p.id == id).tiers.length, 2);

      // 2) MOQ + termin + 3 kademe → anonim product_detail yeni fiyatları ve maliyeti gösterir.
      await admin.updateProductTerms(
        id,
        const ProductTerms(
          moq: 600,
          leadTimeDays: 30,
          tiers: [(minQty: 600, priceUsd: 3.95), (minQty: 1200, priceUsd: 3.70), (minQty: 3000, priceUsd: 3.40)],
        ),
      );
      final d = await anon.rpc<dynamic>('product_detail', params: {'p_slug': slug, 'p_dest_port': 'VELAG'});
      final detail = ProductDetail.fromJson((d as Map).cast<String, dynamic>());
      expect(detail.moq, 600);
      expect(detail.leadTimeDays, 30);
      expect(detail.tiers.map((t) => t.minQty), [600, 1200, 3000], reason: 'eski 500/1000 kademeleri silindi');
      expect(detail.tiers.map((t) => t.unitPriceUsd), [3.95, 3.70, 3.40]);
      expect(detail.landed, isNotNull);
      expect(detail.landed!.unitPriceUsd, 3.95);
      expect(detail.landed!.qty, 600);

      // 2b) O7: atomik — kademe reddedilirse MOQ/termin de değişmez (yarım yazım yok).
      await expectLater(
        admin.updateProductTerms(
          id,
          const ProductTerms(
            moq: 700,
            leadTimeDays: 40,
            tiers: [(minQty: 700, priceUsd: 3.9), (minQty: 1400, priceUsd: 0)],
          ),
        ),
        throwsA(isA<RepoException>()),
      );
      final kept = await anon.rpc<dynamic>('product_detail', params: {'p_slug': slug, 'p_dest_port': 'VELAG'});
      final keptD = ProductDetail.fromJson((kept as Map).cast<String, dynamic>());
      expect(keptD.moq, 600, reason: 'kademe hatasında MOQ yarım yazılmamalı');
      expect(keptD.leadTimeDays, 30);
      expect(keptD.tiers.map((t) => t.minQty), [600, 1200, 3000]);

      // 3) Başka tedarikçi bu ürünü güncelleyemez (RLS: satır görünmez, değişmez).
      final b = await _supplier('b');
      await expectLater(
        SupabaseCatalogAdmin(b)
            .updateProductTerms(id, const ProductTerms(moq: 1, leadTimeDays: 1, tiers: [(minQty: 1, priceUsd: 0.01)])),
        throwsA(isA<RepoException>().having((e) => e.code, 'code', 'product_not_found')),
      );
      final upd = await b.client.from('products').update({'status': 'paused'}).eq('id', id).select('id');
      expect(upd, isEmpty);
      await expectLater(
        b.client.from('price_tiers').insert({'product_id': id, 'min_qty': 1, 'unit_price_usd': 0.01}),
        throwsA(isA<PostgrestException>()),
      );
      final still = await anon.from('price_tiers').select('min_qty').eq('product_id', id);
      expect(still.length, 3);

      // 4) Duraklat → anonim liste/ürün sayfasında yok; sahibinin listesinde "paused".
      await admin.setProductStatus(id, ProductStatus.paused);
      expect(await anon.rpc<dynamic>('product_detail', params: {'p_slug': slug}), isNull);
      final listed = await anon.rpc<dynamic>('list_products', params: {'p_query': 'Termo IT $_run'});
      expect((listed as List).where((r) => (r as Map)['id'] == id), isEmpty);
      final after = await admin.watchMyProducts().firstWhere(
        (l) => l.any((p) => p.id == id && p.status == ProductStatus.paused),
      );
      expect(after, isNotEmpty);

      // 5) Doğrulama isteği: önce eksik bilgi → unvan + vergi no → pending; vitrinde görünür.
      await expectLater(
        admin.requestVerification(),
        throwsA(isA<RepoException>().having((e) => e.code, 'code', 'missing_company_details')),
      );
      await a.client
          .from('company_private')
          .update({'legal_name': 'Catalogo IT $_run A.Ş.', 'tax_id': '1234567890'})
          .eq('company_id', a.context.account!.companyId);
      await admin.requestVerification(note: 'IT');
      final co = await admin.myCompany();
      expect(co.verification, Verification.pending);
      expect(co.verificationRequestedAt, isNotNull);
      await expectLater(
        admin.requestVerification(),
        throwsA(isA<RepoException>().having((e) => e.code, 'code', 'already_requested')),
      );
      final pub = await SupabaseCatalogAdmin(a).supplierBySlug(co.slug);
      expect(pub, isNotNull);
      expect(pub!.summary.verification, Verification.pending);
    } finally {
      await a.client.from('products').delete().eq('id', id);
    }
    expect(await anon.from('products').select('id').eq('id', id), isEmpty);
  });
}
