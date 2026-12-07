import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/domain/models.dart';
import 'package:trato/l10n/l10n.dart';

void main() {
  group('LocalizedText geri düşme: kullanıcı dili → es → en → tr', () {
    test('sıra', () {
      expect(LocalizedText.fallbackOrder('tr'), ['tr', 'es', 'en']);
      expect(LocalizedText.fallbackOrder('en'), ['en', 'es', 'tr']);
      expect(LocalizedText.fallbackOrder('es'), ['es', 'en', 'tr']);
    });

    test('kullanıcı dili varsa o', () {
      const t = LocalizedText({'es': 'Termo', 'tr': 'Termos', 'en': 'Flask'});
      expect(t.resolve('tr'), 'Termos');
      expect(t.resolve('en'), 'Flask');
    });

    test('yoksa es, sonra en, sonra tr', () {
      expect(const LocalizedText({'es': 'Termo', 'en': 'Flask'}).resolve('tr'), 'Termo');
      expect(const LocalizedText({'en': 'Flask', 'tr': 'Termos'}).resolve('es'), 'Flask');
      expect(const LocalizedText({'tr': 'Termos'}).resolve('es'), 'Termos');
    });

    test('boş dizeler atlanır; hiçbiri yoksa boş', () {
      expect(const LocalizedText({'tr': '', 'es': '  ', 'en': 'Flask'}).resolve('tr'), 'Flask');
      expect(const LocalizedText({}).resolve('es'), '');
    });

    test('jsonb dışında düz dize es kabul edilir', () {
      expect(LocalizedText.fromJson('Termo').resolve('tr'), 'Termo');
    });
  });

  group('Arayüz dili seçimi', () {
    test('kayıtlı dil önce gelir', () {
      expect(resolveAppLocale(saved: 'tr', device: const [Locale('en')]), const Locale('tr'));
    });

    test('kayıt yoksa desteklenen ilk cihaz dili', () {
      expect(resolveAppLocale(device: const [Locale('fr'), Locale('en', 'US')]), const Locale('en'));
      expect(resolveAppLocale(device: const [Locale('es', 'VE')]), const Locale('es'));
    });

    test('hiçbiri desteklenmiyorsa es', () {
      expect(resolveAppLocale(device: const [Locale('fr'), Locale('de')]), const Locale('es'));
      expect(resolveAppLocale(saved: 'pt'), const Locale('es'));
    });
  });

  test('ARB dosyalarında anahtarlar eşit (es şablon)', () {
    Set<String> keys(String lang) {
      final m = jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;
      return m.keys.where((k) => !k.startsWith('@')).toSet();
    }

    final es = keys('es');
    expect(keys('tr'), es);
    expect(keys('en'), es);
  });

  test('ARB metinlerinde marka adı geçmez (yalnız brand.dart)', () {
    for (final lang in ['es', 'tr', 'en']) {
      final s = File('lib/l10n/app_$lang.arb').readAsStringSync();
      expect(s.toLowerCase().contains('trato'), isFalse, reason: 'app_$lang.arb');
    }
  });
}
