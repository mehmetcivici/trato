import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Bütün testler için: gerçek Archivo (değişken) ve Material ikon yazı tipi
/// yüklenir; yoksa metin kutucuk (Ahem) olarak çizilir ve altın görüntüler
/// anlamsızlaşır. Tarih sembolleri es/tr/en için hazırlanır.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();

  final archivo = FontLoader('Archivo')..addFont(rootBundle.load('assets/fonts/Archivo-Variable.ttf'));
  await archivo.load();

  final icons = FontLoader('MaterialIcons')..addFont(_materialIcons());
  await icons.load();

  await testMain();
}

Future<ByteData> _materialIcons() async {
  try {
    return await rootBundle.load('fonts/MaterialIcons-Regular.otf');
  } catch (_) {
    // Paket demetinde yoksa SDK önbelleğinden.
    final root = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
    final bytes = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync();
    return ByteData.sublistView(bytes);
  }
}
