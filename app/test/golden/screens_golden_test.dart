@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trato/app/app.dart';
import 'package:trato/data/fixture/fixture_backend.dart';

import '../helpers.dart';

/// Altın ekran görüntüleri: gerçek Archivo ile, üç biçimde.
/// Üretmek: `flutter test --update-goldens --tags golden`
/// Belgelere kopyalamak: `tool/update_shots.sh`
///
/// Dosya adı: `goldens/app-<ekran>-<boyut>[-dark].png`
const _screens = <String, String>{
  'market': '/',
  'product': '/producto/termo-acero-inox-1l',
  'messages': '/mensajes/c-karadeniz',
  'gallery': '/dev/galeria',
};

String _sizeName(Device f) => switch (f) {
  Device.phone => 'phone',
  Device.tablet => 'tablet',
  Device.desktop => 'desktop',
};

void main() {
  for (final entry in _screens.entries) {
    for (final form in Device.values) {
      testWidgets('${entry.key} · ${_sizeName(form)}', (tester) async {
        await pumpApp(tester, form: form, location: entry.value, endlessAnimations: entry.key == 'gallery');
        try {
          await expectLater(
            find.byType(TratoApp),
            matchesGoldenFile('goldens/app-${entry.key}-${_sizeName(form)}.png'),
          );
        } finally {
          resetPlatform();
        }
      });
    }
  }

  for (final form in Device.values) {
    testWidgets('market · ${_sizeName(form)} · dark', (tester) async {
      await pumpApp(tester, form: form, theme: ThemeMode.dark);
      try {
        await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-market-${_sizeName(form)}-dark.png'));
      } finally {
        resetPlatform();
      }
    });
  }

  // Uzun metin denetimi: tr ve en arayüzde ürün ve pazar ekranları.
  for (final lang in ['tr', 'en']) {
    testWidgets('product · phone · $lang', (tester) async {
      await pumpApp(tester, form: Device.phone, location: '/producto/termo-acero-inox-1l', locale: lang);
      try {
        await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-product-phone-$lang.png'));
      } finally {
        resetPlatform();
      }
    });
    testWidgets('market · desktop · $lang', (tester) async {
      await pumpApp(tester, form: Device.desktop, locale: lang);
      try {
        await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-market-desktop-$lang.png'));
      } finally {
        resetPlatform();
      }
    });
  }

  // Kimlik ekranları ve tedarikçi kabuğu.
  const authScreens = <String, (String, AuthStart)>{
    'signin': ('/entrar', AuthStart.anonymous),
    'signup': ('/registro', AuthStart.anonymous),
    'onboarding': ('/registro/empresa', AuthStart.needsOnboarding),
    'supplier': ('/mis-productos', AuthStart.supplier),
  };
  for (final e in authScreens.entries) {
    for (final form in [Device.phone, Device.desktop, if (e.key == 'supplier') Device.tablet]) {
      testWidgets('${e.key} · ${_sizeName(form)}', (tester) async {
        await pumpApp(tester, form: form, location: e.value.$1, auth: e.value.$2);
        try {
          await expectLater(find.byType(TratoApp), matchesGoldenFile('goldens/app-${e.key}-${_sizeName(form)}.png'));
        } finally {
          resetPlatform();
        }
      });
    }
  }
}
