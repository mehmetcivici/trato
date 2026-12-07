import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import '../data/image_cache.dart';

/// Diskte önbellekli ağ görseli (bağımlılıksız, hafif).
///
/// Katalog görselleri değişmez yol adlarıyla yüklendiği için süre/ETag
/// denetimi yok: dosya bir kez inince uygulama önbellek klasöründen okunur
/// (`<cache>/img/<fnv64(url)>`). Klasör [ImageDiskCache] ile 150 MB'a sınırlıdır. Bellekteki önbellek Flutter'ın
/// `ImageCache`'idir. Kalıcı ve büyük bir önbellek gerekirse yerine
/// `cached_network_image` konabilir; arayüz yalnız [ImageProvider] görür.
@immutable
class DiskCachedImage extends ImageProvider<DiskCachedImage> {
  const DiskCachedImage(this.url, {this.scale = 1});

  final String url;
  final double scale;

  static ImageDiskCache? _store;
  static final Map<String, Future<Uint8List>> _inflight = {};

  /// Disk önbelleği (150 MB sınırlı, en eski kullanılandan silinir). Testler
  /// geçici klasörle geçersiz kılar.
  static Future<ImageDiskCache> store() async => _store ??= ImageDiskCache(
    dir: Directory('${(await getApplicationCacheDirectory()).path}/img'),
    maxBytes: ImageDiskCache.defaultMaxBytes,
  );

  @visibleForTesting
  static set debugStore(ImageDiskCache? v) => _store = v;

  @override
  Future<DiskCachedImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(DiskCachedImage key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(
    codec: _bytes(key.url).then((b) async => decode(await ui.ImmutableBuffer.fromUint8List(b))),
    scale: key.scale,
    debugLabel: key.url,
  );

  static String _name(String url) {
    var h = 0xcbf29ce484222325;
    for (final c in url.codeUnits) {
      h ^= c;
      h = (h * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return h.toUnsigned(64).toRadixString(16);
  }

  static Future<Uint8List> _bytes(String url) => _inflight.putIfAbsent(url, () async {
    try {
      final store = await DiskCachedImage.store();
      final name = _name(url);
      final hit = await store.read(name);
      if (hit != null) return Uint8List.fromList(hit);
      final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      try {
        final res = await (await http.getUrl(Uri.parse(url))).close().timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
        final b = await consolidateHttpClientResponseBytes(res);
        await store.write(name, b);
        return b;
      } finally {
        http.close();
      }
    } finally {
      unawaited(Future<void>.delayed(Duration.zero, () => _inflight.remove(url)));
    }
  });

  @override
  bool operator ==(Object other) => other is DiskCachedImage && other.url == url && other.scale == scale;

  @override
  int get hashCode => Object.hash(url, scale);
}
