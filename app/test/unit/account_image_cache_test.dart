import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:trato/data/image_cache.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('trato_img_test'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  List<int> bytes(int n) => List.filled(n, 7);

  Future<void> put(ImageDiskCache c, String name, int size, DateTime used) async {
    await c.write(name, bytes(size));
    await c.fileFor(name).setLastModified(used);
  }

  test('boyut: dosyaların toplamı', () async {
    final c = ImageDiskCache(dir: dir, maxBytes: 1000, trimEvery: 1000);
    expect(await c.size(), 0);
    await c.write('a', bytes(300));
    await c.write('b', bytes(200));
    expect(await c.size(), 500);
  });

  test('sınır altındaysa hiçbir şey silinmez', () async {
    final c = ImageDiskCache(dir: dir, maxBytes: 1000, trimEvery: 1000);
    await c.write('a', bytes(400));
    await c.write('b', bytes(500));
    expect(await c.trim(), 0);
    expect(await c.size(), 900);
  });

  test('sınır aşılınca en eski kullanılandan silinir ve %90 hedefe inilir', () async {
    final c = ImageDiskCache(dir: dir, maxBytes: 1000, trimEvery: 1000);
    final t0 = DateTime(2026, 1, 1);
    await put(c, 'eski', 400, t0);
    await put(c, 'orta', 400, t0.add(const Duration(days: 1)));
    await put(c, 'yeni', 400, t0.add(const Duration(days: 2)));
    expect(await c.size(), 1200);
    final freed = await c.trim();
    expect(freed, 400);
    expect(c.fileFor('eski').existsSync(), isFalse);
    expect(c.fileFor('orta').existsSync(), isTrue);
    expect(c.fileFor('yeni').existsSync(), isTrue);
    expect(await c.size(), lessThanOrEqualTo(900));
  });

  test('okunan dosya "kullanılmış" sayılır: eskiye rağmen kalır', () async {
    final c = ImageDiskCache(dir: dir, maxBytes: 1000, trimEvery: 1000);
    final t0 = DateTime(2026, 1, 1);
    await put(c, 'eski', 400, t0);
    await put(c, 'orta', 400, t0.add(const Duration(days: 1)));
    await put(c, 'yeni', 400, t0.add(const Duration(days: 2)));
    await c.read('eski');
    await Future<void>.delayed(const Duration(milliseconds: 50)); // touch tamamlansın
    await c.trim();
    expect(c.fileFor('eski').existsSync(), isTrue, reason: 'yeni kullanıldı');
    expect(c.fileFor('orta').existsSync(), isFalse, reason: 'en eski kullanılan silinir');
  });

  test('yazma periyodik kırpar (her trimEvery yazmada)', () async {
    final c = ImageDiskCache(dir: dir, maxBytes: 500, trimEvery: 3);
    final t0 = DateTime(2026, 1, 1);
    await put(c, 'a', 300, t0);
    await put(c, 'b', 300, t0.add(const Duration(days: 1)));
    await c.write('c', bytes(300)); // 3. yazma → kırpma tetiklenir
    for (var i = 0; i < 20 && await c.size() > 500; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(await c.size(), lessThanOrEqualTo(500));
    expect(c.fileFor('a').existsSync(), isFalse);
  });

  test('clear hepsini siler ve boşaltılan baytı döndürür', () async {
    final c = ImageDiskCache(dir: dir, maxBytes: 1000, trimEvery: 1000);
    await c.write('a', bytes(120));
    await c.write('b', bytes(80));
    expect(await c.clear(), 200);
    expect(await c.size(), 0);
  });

  test('klasör yoksa boyut sıfır, kırpma hata vermez', () async {
    final c = ImageDiskCache(dir: Directory('${dir.path}/yok'), maxBytes: 10);
    expect(await c.size(), 0);
    expect(await c.trim(), 0);
    expect(await c.clear(), 0);
  });

  test('varsayılan sınır 150 MB', () {
    expect(ImageDiskCache.defaultMaxBytes, 150 * 1024 * 1024);
  });
}
