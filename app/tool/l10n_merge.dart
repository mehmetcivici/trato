// ARB parçalarını birleştirir: lib/l10n/parts/<özellik>.<dil>.arb → lib/l10n/app_<dil>.arb
//
//   dart run tool/l10n_merge.dart          # birleştir + doğrula
//   dart run tool/l10n_merge.dart --check  # yalnız doğrula (dosya yazmaz; CI/test için)
//
// Kurallar (app/CONVENTIONS.md):
// * Her özellik kendi parçasını yazar; anahtarlar özellik önekiyle başlar
//   (core hariç): `auth*`, `supplier*` …
// * es şablondur; `@anahtar` açıklamaları/yer tutucuları yalnız es parçasında.
// * Aynı anahtar iki parçada olamaz; üç dilde anahtar kümeleri eşit olmalı.
// Sonra: `flutter gen-l10n` (ya da `flutter test`/`flutter run` kendisi üretir).
import 'dart:convert';
import 'dart:io';

const langs = ['es', 'tr', 'en'];

void main(List<String> args) {
  final check = args.contains('--check');
  final dir = Directory('lib/l10n/parts');
  if (!dir.existsSync()) {
    stderr.writeln('lib/l10n/parts yok (uygulama kökünden çalıştırın)');
    exit(2);
  }
  final features = <String>{};
  for (final f in dir.listSync().whereType<File>()) {
    final name = f.uri.pathSegments.last;
    final m = RegExp(r'^([a-z0-9_]+)\.(es|tr|en)\.arb$').firstMatch(name);
    if (m == null) {
      stderr.writeln('Tanınmayan dosya: $name (beklenen <özellik>.<dil>.arb)');
      exit(2);
    }
    features.add(m.group(1)!);
  }
  final ordered = [...features]..sort((a, b) => a == 'core' ? -1 : (b == 'core' ? 1 : a.compareTo(b)));

  final errors = <String>[];
  final merged = <String, Map<String, dynamic>>{};
  final keySets = <String, Set<String>>{};
  for (final lang in langs) {
    final out = <String, dynamic>{'@@locale': lang};
    final owner = <String, String>{};
    for (final feature in ordered) {
      final file = File('lib/l10n/parts/$feature.$lang.arb');
      if (!file.existsSync()) {
        errors.add('$feature.$lang.arb eksik');
        continue;
      }
      final Map<String, dynamic> part;
      try {
        part = (jsonDecode(file.readAsStringSync()) as Map).cast<String, dynamic>();
      } on FormatException catch (e) {
        errors.add('$feature.$lang.arb geçersiz JSON: ${e.message}');
        continue;
      }
      for (final e in part.entries) {
        if (e.key == '@@locale') continue;
        if (e.key.startsWith('@') && lang != 'es') {
          errors.add('$feature.$lang.arb: "${e.key}" açıklaması yalnız es parçasında olmalı');
          continue;
        }
        final prev = owner[e.key];
        if (prev != null) {
          errors.add('"${e.key}" hem $prev hem $feature parçasında ($lang)');
          continue;
        }
        owner[e.key] = feature;
        out[e.key] = e.value;
      }
    }
    merged[lang] = out;
    keySets[lang] = {
      for (final k in out.keys)
        if (!k.startsWith('@')) k,
    };
  }
  for (final lang in langs.skip(1)) {
    final missing = keySets['es']!.difference(keySets[lang]!);
    final extra = keySets[lang]!.difference(keySets['es']!);
    if (missing.isNotEmpty) errors.add('$lang eksik: ${missing.join(', ')}');
    if (extra.isNotEmpty) errors.add('$lang fazla: ${extra.join(', ')}');
  }
  if (errors.isNotEmpty) {
    stderr.writeln(errors.join('\n'));
    exit(1);
  }

  const encoder = JsonEncoder.withIndent('  ');
  var stale = false;
  for (final lang in langs) {
    final file = File('lib/l10n/app_$lang.arb');
    final text = '${encoder.convert(merged[lang])}\n';
    if (check) {
      if (!file.existsSync() || file.readAsStringSync() != text) stale = true;
    } else {
      file.writeAsStringSync(text);
    }
  }
  if (check && stale) {
    stderr.writeln('app_*.arb parçalarla güncel değil: dart run tool/l10n_merge.dart');
    exit(1);
  }
  stdout.writeln(
    '${keySets['es']!.length} anahtar, ${ordered.length} parça (${ordered.join(', ')})${check ? ' — güncel' : ''}',
  );
}
