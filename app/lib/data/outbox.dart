import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'repositories.dart';

/// Çevrimdışı mesaj kuyruğu (BRIEF §1.7).
///
/// Mesaj önce kuyruğa yazılır, sonra sırayla gönderilir. Gönderim başarısızsa
/// sıra korunur ve bir sonraki [flush]'ta (bağlantı gelince) yeniden denenir.
/// `send_message` aynı `client_id` için mevcut satırı döndürdüğünden tekrar
/// gönderim çift mesaj üretmez.
///
/// Kuyruk kullanıcıya bağlıdır ([bindTo]): her kullanıcının kaydı diskte ayrı
/// anahtardadır, bellekte yalnız bağlı kullanıcınınki durur. [currentOwner]
/// verilmişse bir mesaj yalnız sahibi oturumdayken gönderilir (A'nın bekleyen
/// mesajı B'nin oturumuyla asla gönderilmez). Çıkışta [discard] kaydı siler.
class Outbox {
  Outbox({
    required this.store,
    required this.sender,
    bool Function(Object error)? isRetryable,
    this._isConnectivity,
    this._currentOwner,
  }) : _isRetryable = isRetryable ?? ((_) => true);

  /// Bağlantı dışı yeniden denenebilir hatada (ör. eşlenmemiş `unknown`) bir
  /// mesajın en çok deneme sayısı; sonra [failed]'e düşer ("gönderilemedi,
  /// yeniden dene") ve arkasındaki mesajlar gider (kuyruk kilitlenmez).
  static const maxAttempts = 5;

  /// Bağlantı hatası (ağ yok, zaman aşımı, hız sınırı): sınırsız beklenir.
  /// null → tüm yeniden denenebilir hatalar sınırsız (eski davranış).
  final bool Function(Object error)? _isConnectivity;

  /// client_id → bağlantı dışı hata sayısı (oturum içi).
  final Map<String, int> _attempts = {};

  /// Geçici hata (ağ yok, zaman aşımı, hız sınırı) → kuyrukta kalır, sıra
  /// korunur; kalıcı hata (ör. `body_too_long`) → [failed]'e taşınır.
  final bool Function(Object error) _isRetryable;

  /// Oturumdaki kullanıcı (gönderim anında sorulur). null verilirse (yalın
  /// kuyruk, birim testleri) sahip denetimi yapılmaz.
  final String? Function()? _currentOwner;
  final List<OutgoingMessage> _failed = [];

  /// Son geçici hata (ör. `rate_limited` bekleme süresi için).
  Object? lastError;

  List<OutgoingMessage> get failed => List.unmodifiable(_failed);

  /// Kuyruğun bağlı olduğu kullanıcı; null: sahipsiz (yalnız bellekte tutulur).
  String? get owner => _owner;
  String? _owner;

  /// Her [bindTo]'da artar; süren yükleme/gönderim eski kullanıcıya aitse
  /// sonucunu yeni kullanıcının listesine yazmasın diye.
  int _generation = 0;

  /// Başarısız mesajı yeniden kuyruğa alır.
  Future<void> retry(String clientId) async {
    final i = _failed.indexWhere((m) => m.clientId == clientId);
    if (i < 0) return;
    final m = _failed.removeAt(i);
    _attempts.remove(clientId);
    _pending.add(m);
    await _save(_owner, _generation);
    _emit();
    await flush();
  }

  final OutboxStore store;

  /// Tek mesajı sunucuya gönderir (Supabase'de `send_message` RPC'si).
  final Future<void> Function(OutgoingMessage) sender;

  final List<OutgoingMessage> _pending = [];
  final _changes = StreamController<List<OutgoingMessage>>.broadcast();
  Future<void>? _loading;

  List<OutgoingMessage> get pending => List.unmodifiable(_pending);
  Stream<List<OutgoingMessage>> get changes => _changes.stream;

  /// Bağlı kullanıcının diskteki kaydını (bir kez) yükler.
  Future<void> load() => _loading ??= _load(_owner, _generation);

  Future<void> _load(String? owner, int gen) async {
    if (owner == null) return;
    final items = await store.load(owner);
    final failed = await store.loadFailed(owner);
    if (gen != _generation) return;
    final ids = {for (final m in _pending) m.clientId};
    _pending.insertAll(0, [
      for (final m in items)
        if (!ids.contains(m.clientId)) m,
    ]);
    final failedIds = {for (final m in _failed) m.clientId};
    _failed.insertAll(0, [
      for (final m in failed)
        if (!failedIds.contains(m.clientId) && !ids.contains(m.clientId)) m,
    ]);
    _emit();
  }

  /// Kuyruğu [owner]'ın kuyruğuna çevirir. Önceki kullanıcının bekleyen ve
  /// başarısız mesajları bellekten bırakılır (diskte kendi anahtarında kalır;
  /// silmek için [discard]). Aynı kullanıcıyla çağrı yüklemeyi bekler, başka iş yapmaz.
  Future<void> bindTo(String? owner) {
    final loading = _loading;
    if (owner == _owner && loading != null) return loading;
    _generation++;
    _owner = owner;
    _pending.clear();
    _failed.clear();
    _attempts.clear();
    lastError = null;
    _emit();
    return _loading = _load(owner, _generation);
  }

  /// Çıkış: [owner]'ın kuyruğunu bellekten ve diskten siler.
  Future<void> discard(String owner) async {
    if (_owner == owner) await bindTo(null);
    await store.clear(owner);
  }

  Future<void> enqueue(OutgoingMessage m) async {
    final gen = _generation;
    await load();
    // Beklerken kullanıcı değiştiyse mesaj yeni kullanıcının kuyruğuna girmez.
    if (gen != _generation) return;
    if (_pending.any((p) => p.clientId == m.clientId)) return;
    _pending.add(m);
    await _save(_owner, gen);
    _emit();
  }

  Future<void> _save(String? owner, int gen) async {
    if (owner == null || gen != _generation) return;
    await store.save(owner, _pending);
    // Başarısızlar da kalıcı: uygulama yeniden açılınca "gönderilemedi" görünür (O4).
    await store.saveFailed(owner, _failed);
  }

  bool _ownerIsCurrent(String? owner) {
    final current = _currentOwner;
    if (current == null) return true;
    return owner != null && current() == owner;
  }

  /// Kuyruktakileri sırayla gönderir. İlk hatada durur (sıra bozulmasın).
  /// Süren boşaltma varsa onu bekler (eşzamanlı iki boşaltma sırayı bozmasın);
  /// süren boşaltma önceki kullanıcıya aitse bittikten sonra yenisini başlatır.
  Future<int> flush() {
    final running = _running;
    if (running != null) {
      return _runningGen == _generation ? running : running.then((_) => flush());
    }
    _runningGen = _generation;
    final f = _flush();
    _running = f;
    return f.whenComplete(() => _running = null);
  }

  Future<int>? _running;
  int _runningGen = -1;

  Future<int> _flush() async {
    await load();
    final gen = _generation;
    final owner = _owner;
    var sent = 0;
    while (_pending.isNotEmpty && gen == _generation && _ownerIsCurrent(owner)) {
      final m = _pending.first;
      try {
        await sender(m);
        lastError = null;
      } catch (e) {
        if (gen != _generation) break;
        final connectivity = _isConnectivity;
        final limited = connectivity != null && !connectivity(e);
        final tries = limited ? (_attempts[m.clientId] = (_attempts[m.clientId] ?? 0) + 1) : 0;
        if (_isRetryable(e) && (!limited || tries < maxAttempts)) {
          lastError = e;
          break;
        }
        _attempts.remove(m.clientId);
        _pending.remove(m);
        _failed.add(m);
        await _save(owner, gen);
        _emit();
        continue;
      }
      if (gen != _generation) break;
      _attempts.remove(m.clientId);
      _pending.remove(m);
      sent++;
      await _save(owner, gen);
      _emit();
    }
    return sent;
  }

  void _emit() {
    if (!_changes.isClosed) _changes.add(pending);
  }

  Future<void> dispose() => _changes.close();
}

/// Kullanıcı başına kuyruk kaydı.
abstract interface class OutboxStore {
  Future<List<OutgoingMessage>> load(String owner);
  Future<void> save(String owner, List<OutgoingMessage> items);

  /// Kalıcı hatayla gönderilemeyenler ("gönderilemedi, yeniden dene").
  Future<List<OutgoingMessage>> loadFailed(String owner);
  Future<void> saveFailed(String owner, List<OutgoingMessage> items);

  /// Kullanıcının kuyruğunu ve başarısızlarını siler.
  Future<void> clear(String owner);
}

class MemoryOutboxStore implements OutboxStore {
  final Map<String, List<OutgoingMessage>> _items = {};
  final Map<String, List<OutgoingMessage>> _failed = {};

  /// Kaydı olan kullanıcılar (testler).
  Iterable<String> get owners => _items.keys;

  @override
  Future<List<OutgoingMessage>> load(String owner) async => [...?_items[owner]];

  @override
  Future<void> save(String owner, List<OutgoingMessage> items) async =>
      items.isEmpty ? _items.remove(owner) : _items[owner] = [...items];

  @override
  Future<List<OutgoingMessage>> loadFailed(String owner) async => [...?_failed[owner]];

  @override
  Future<void> saveFailed(String owner, List<OutgoingMessage> items) async =>
      items.isEmpty ? _failed.remove(owner) : _failed[owner] = [...items];

  @override
  Future<void> clear(String owner) async {
    _items.remove(owner);
    _failed.remove(owner);
  }
}

/// Uygulama kapanıp açılsa da kuyruk kaybolmasın diye: anahtar
/// `outbox.v2.<kullanıcı>`. Eski `outbox.v1` kaydının sahibi belli olmadığından
/// hiçbir oturumda gönderilmez, ilk kullanımda silinir.
class PrefsOutboxStore implements OutboxStore {
  PrefsOutboxStore(this.prefs) {
    unawaited(_dropLegacy());
  }

  final SharedPreferences prefs;
  static const legacyKey = 'outbox.v1';
  static const keyPrefix = 'outbox.v2.';

  static String keyFor(String owner) => '$keyPrefix$owner';

  /// Başarısızlar ayrı anahtarda (kuyruk anahtarının önekiyle çakışmasın).
  static const failedPrefix = 'outbox.failed.v1.';
  static String failedKeyFor(String owner) => '$failedPrefix$owner';

  Future<void> _dropLegacy() async {
    if (prefs.containsKey(legacyKey)) await prefs.remove(legacyKey);
  }

  @override
  Future<List<OutgoingMessage>> load(String owner) async {
    await _dropLegacy();
    return _read(keyFor(owner));
  }

  @override
  Future<void> save(String owner, List<OutgoingMessage> items) => _write(keyFor(owner), items);

  @override
  Future<List<OutgoingMessage>> loadFailed(String owner) => _read(failedKeyFor(owner));

  @override
  Future<void> saveFailed(String owner, List<OutgoingMessage> items) => _write(failedKeyFor(owner), items);

  Future<List<OutgoingMessage>> _read(String key) async {
    final raw = prefs.getString(key);
    if (raw == null) return [];
    try {
      final list = (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>();
      return [for (final j in list) OutgoingMessage.fromJson(j)];
    } catch (_) {
      // Bozuk kayıt: göndermek yerine at.
      await prefs.remove(key);
      return [];
    }
  }

  Future<void> _write(String key, List<OutgoingMessage> items) async {
    if (items.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, jsonEncode([for (final m in items) m.toJson()]));
    }
  }

  @override
  Future<void> clear(String owner) async {
    await prefs.remove(keyFor(owner));
    await prefs.remove(failedKeyFor(owner));
  }
}
