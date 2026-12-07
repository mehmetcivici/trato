import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Son başarılı yanıtların disk önbelleği (yavaş/kesintili bağlantı için).
///
/// Açılışta ekran önce buradan çizilir, sonra ağdan tazelenir; "son güncelleme"
/// bilgisi [CachedJson.savedAt]'tan gelir. Ham JSON saklanır (modellerin
/// `fromJson`'ı ağ yanıtıyla aynı biçimi okur).
class JsonCache {
  JsonCache(this._prefs);

  final SharedPreferences _prefs;
  static const _prefix = 'cache.v1.';

  CachedJson? read(String key) {
    final raw = _prefs.getString('$_prefix$key');
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return CachedJson(m['v'], DateTime.parse(m['at'] as String));
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String key, Object? value, DateTime at) =>
      _prefs.setString('$_prefix$key', jsonEncode({'at': at.toIso8601String(), 'v': value}));

  /// Oturuma bağlı kayıtlar (konuşma, sipariş) çıkışta silinir.
  Future<void> clearScope(String scope) async {
    for (final k in _prefs.getKeys().where((k) => k.startsWith('$_prefix$scope'))) {
      await _prefs.remove(k);
    }
  }
}

class CachedJson {
  const CachedJson(this.value, this.savedAt);
  final Object? value;
  final DateTime savedAt;
}
