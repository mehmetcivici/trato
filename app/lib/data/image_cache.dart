import 'dart:async';
import 'dart:io';

/// Görsel disk önbelleği: boyut sınırı ve en eski kullanılandan silme.
///
/// Dosya "kullanım zamanı" olarak `lastModified` tutulur: her okumada
/// [touch] ile yenilenir, böylece [trim] en az kullanılanı önce siler.
class ImageDiskCache {
  ImageDiskCache({required this.dir, this.maxBytes = defaultMaxBytes, this.trimEvery = 24});

  /// 150 MB.
  static const defaultMaxBytes = 150 * 1024 * 1024;

  final Directory dir;
  final int maxBytes;

  /// Kaç yazmada bir kırpılsın (her yazmada dizini taramamak için).
  final int trimEvery;
  int _writes = 0;
  Future<void>? _trimming;

  File fileFor(String name) => File('${dir.path}/$name');

  /// Okuma: varsa baytları verir ve kullanım zamanını yeniler.
  Future<List<int>?> read(String name) async {
    final f = fileFor(name);
    if (!await f.exists()) return null;
    final bytes = await f.readAsBytes();
    unawaited(touch(f));
    return bytes;
  }

  Future<void> write(String name, List<int> bytes) async {
    await dir.create(recursive: true);
    await fileFor(name).writeAsBytes(bytes, flush: true);
    if (++_writes % trimEvery == 0) unawaited(trim());
  }

  Future<void> touch(File f) async {
    try {
      await f.setLastModified(DateTime.now());
    } catch (_) {}
  }

  Future<List<(File, FileStat)>> _entries() async {
    if (!await dir.exists()) return const [];
    final out = <(File, FileStat)>[];
    await for (final e in dir.list()) {
      if (e is File) out.add((e, await e.stat()));
    }
    return out;
  }

  /// Kullanılan toplam bayt.
  Future<int> size() async => (await _entries()).fold<int>(0, (s, e) => s + e.$2.size);

  /// Sınırı aşıyorsa en eski kullanılandan silerek sınırın altına (%90) iner.
  /// Silinen bayt sayısını döndürür. Eşzamanlı çağrılar birleşir.
  Future<int> trim() async {
    final running = _trimming;
    if (running != null) {
      await running;
      return 0;
    }
    final c = Completer<void>();
    _trimming = c.future;
    try {
      final entries = await _entries();
      var total = entries.fold<int>(0, (s, e) => s + e.$2.size);
      if (total <= maxBytes) return 0;
      entries.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      final target = (maxBytes * 0.9).floor();
      var freed = 0;
      for (final (f, st) in entries) {
        if (total <= target) break;
        try {
          await f.delete();
          total -= st.size;
          freed += st.size;
        } catch (_) {}
      }
      return freed;
    } finally {
      c.complete();
      _trimming = null;
    }
  }

  /// Hepsini siler; silinen bayt sayısını döndürür.
  Future<int> clear() async {
    var freed = 0;
    for (final (f, st) in await _entries()) {
      try {
        await f.delete();
        freed += st.size;
      } catch (_) {}
    }
    return freed;
  }
}
