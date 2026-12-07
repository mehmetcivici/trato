import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/app/router.dart';
import 'package:trato/domain/models.dart';

/// Gerçek arka uçtan alınmış yanıtlar (test/fixtures_json, 5 Ara 2026):
/// modeller canlı RPC biçimini okuyabiliyor mu.
Object? _load(String name) => jsonDecode(File('test/fixtures_json/$name.json').readAsStringSync());

void main() {
  group('RPC yanıt biçimleri', () {
    test('product_detail → ProductDetail (görsel, lisans, kademe maliyeti, döküm)', () {
      final p = ProductDetail.fromJson((_load('product_detail')! as Map).cast<String, dynamic>());
      expect(p.slug, 'espagueti-500g');
      expect(p.images, isNotEmpty);
      expect(p.images.first.thumbPath, endsWith('-thumb.jpg'));
      expect(p.images.first.credit?.license, isNotNull);
      expect(p.tiers.first.landedUnitUsd, isNotNull);
      expect(p.landed, isNotNull);
      expect(p.landed!.dutyBasis, 'hs');
      expect(p.landed!.dutyHsPrefix, '1902');
      expect(p.landed!.freightConfidence, isNotNull);
      expect(p.supplier.name, isNotEmpty);
    });

    test('list_products → ProductPage (total_count, null görsel/maliyet)', () {
      final rows = [for (final r in _load('list_products')! as List<dynamic>) (r as Map).cast<String, dynamic>()];
      final page = ProductPage.fromRows(rows, 0);
      expect(page.total, greaterThanOrEqualTo(page.items.length));
      expect(page.items.first.priceAtMoqUsd, greaterThan(0));
    });

    test('rfq_board → RfqItem (çeviriler, is_mine)', () {
      final rows = [for (final r in _load('rfq_board')! as List<dynamic>) (r as Map).cast<String, dynamic>()];
      final r = RfqItem.fromJson(rows.first);
      expect(r.titleIn('tr'), isNot(r.title));
      expect(r.mine, isFalse);
    });

    test('my_context → MyContext (alıcı hesabı)', () {
      final c = MyContext.fromJson((_load('my_context')! as Map).cast<String, dynamic>());
      expect(c.signedIn, isTrue);
      expect(c.needsOnboarding, isFalse);
      expect(c.role, AccountRole.buyer);
      expect(c.account!.companyName, isNotEmpty);
    });

    test('reference_data → ReferenceData (limanlar, kategori ağacı, kur)', () {
      final r = ReferenceData.fromJson((_load('reference_data')! as Map).cast<String, dynamic>());
      expect(r.destinations.map((p) => p.code), containsAll(['VELAG', 'VEPBL', 'VEMAR']));
      expect(r.categories, isNotEmpty);
      expect(r.categories.first.productCount, isNotNull);
      expect(r.fx?.rate, greaterThan(0));
    });

    test('Quote kısa numarası id\'den', () {
      expect(Quote.shortNumber('58f41919-cd5a-42b1-b15f-14ce741a2092'), 'COT-58F419');
    });
  });

  group('Kimlik yönlendirmesi', () {
    const anon = AsyncData(MyContext.anonymous);
    const needs = AsyncData(MyContext(email: 'a@b.co'));
    const buyer = AsyncData(
      MyContext(
        email: 'a@b.co',
        account: Account(
          profileId: 'p',
          role: AccountRole.buyer,
          fullName: 'A',
          locale: 'es',
          companyId: 'c',
          companyName: 'C',
          companyVerification: Verification.none,
        ),
      ),
    );
    const supplier = AsyncData(
      MyContext(
        email: 's@b.co',
        account: Account(
          profileId: 'p',
          role: AccountRole.supplier,
          fullName: 'S',
          locale: 'tr',
          companyId: 'c',
          companyName: 'S',
          companyVerification: Verification.none,
        ),
      ),
    );

    test('oturumsuz: pazar/ürün/panolar serbest, mesaj/sipariş/hesap girişe', () {
      for (final p in ['/', '/producto/x', '/proveedores/x', '/solicitudes/1']) {
        expect(authRedirect(anon, Uri.parse(p)), isNull, reason: p);
      }
      expect(authRedirect(anon, Uri.parse('/mensajes/c1')), '/entrar?de=%2Fmensajes%2Fc1');
      expect(authRedirect(anon, Uri.parse('/pedidos')), startsWith('/entrar?de='));
      expect(authRedirect(anon, Uri.parse('/cuenta')), startsWith('/entrar?de='));
    });

    test('profil yok → kayıt tamamlama', () {
      expect(authRedirect(needs, Uri.parse('/')), '/registro/empresa');
      expect(authRedirect(needs, Uri.parse('/registro/empresa')), isNull);
    });

    test('giriş sonrası geri dönüş ve role göre ana sayfa', () {
      expect(authRedirect(buyer, Uri.parse('/entrar?de=%2Fmensajes%2Fc1')), '/mensajes/c1');
      expect(authRedirect(buyer, Uri.parse('/entrar')), '/');
      expect(authRedirect(supplier, Uri.parse('/registro/empresa')), '/mis-productos');
      expect(authRedirect(buyer, Uri.parse('/entrar?de=https://kotu.example')), '/');
    });

    test('D10: tedarikçi yolları alıcıya kapalı (ana sayfaya)', () {
      expect(authRedirect(buyer, Uri.parse('/mis-productos')), '/');
      expect(authRedirect(buyer, Uri.parse('/mis-productos/p1')), '/');
      expect(authRedirect(buyer, Uri.parse('/entrar?de=%2Fmis-productos')), '/');
      expect(authRedirect(supplier, Uri.parse('/mis-productos')), isNull);
      expect(authRedirect(supplier, Uri.parse('/entrar?de=%2Fmis-productos')), '/mis-productos');
    });

    test('bağlam yüklenmeden karar verilmez', () {
      expect(authRedirect(const AsyncLoading(), Uri.parse('/mensajes')), isNull);
    });
  });

  test('ARB parçaları birleşik dosyalarla güncel (tool/l10n_merge.dart --check)', () async {
    final r = await Process.run('dart', ['run', 'tool/l10n_merge.dart', '--check']);
    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
