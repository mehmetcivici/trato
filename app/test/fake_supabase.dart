import 'dart:convert';
import 'dart:io';

/// Birim testleri için yerel sahte "Supabase": yalnız testlerin kullandığı uçlar
/// (auth token/logout/user, my_context, send_message; diğer REST okumaları boş liste).
class FakeSupabase {
  FakeSupabase(this._http);

  static const userA = '00000000-0000-4000-8000-00000000000a';
  static const userB = '00000000-0000-4000-8000-00000000000b';

  final HttpServer _http;
  String get url => 'http://127.0.0.1:${_http.port}';

  /// (gönderen kullanıcı, client_id)
  final List<(String, String)> sendMessageCalls = [];

  /// true: send_message 503 döner (gönderim olmasın ama denendiyse kaydedilsin).
  bool holdSend = false;
  bool failLogout = false;

  /// Şifre değiştirme (`PUT /auth/v1/user`): mevcut şifre ve yanıt kipi.
  String password = 'secreto123';
  final List<String> passwordUpdates = [];

  /// true: hata yanıtında kod yok (eski GoTrue), yalnız ileti.
  bool legacyErrors = false;

  /// null değilse şifre isteği bu durum koduyla düşer (ör. 500).
  int? failPasswordWith;

  /// true: GoTrue "güvenli şifre değişimi" — yeniden kimlik doğrulama ister.
  bool requireReauth = false;

  static Future<FakeSupabase> start() async {
    final s = FakeSupabase(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    s._http.listen(s._handle);
    return s;
  }

  Future<void> close() => _http.close(force: true);

  static String _jwt(String sub, String email) {
    String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
    return '${b64({'alg': 'HS256', 'typ': 'JWT'})}.${b64({'sub': sub, 'email': email, 'role': 'authenticated', 'aud': 'authenticated', 'exp': exp})}.c2ln';
  }

  static String? _userOf(HttpRequest r) {
    final auth = r.headers.value(HttpHeaders.authorizationHeader) ?? '';
    final parts = auth.replaceFirst('Bearer ', '').split('.');
    if (parts.length != 3) return null;
    try {
      final p = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) as Map<String, dynamic>;
      return p['sub'] as String?;
    } catch (_) {
      return null;
    }
  }

  Future<void> _handle(HttpRequest r) async {
    final body = await utf8.decoder.bind(r).join();
    final path = r.uri.path;
    final user = _userOf(r);
    Object? out;
    var status = 200;
    if (path == '/auth/v1/token') {
      final j = jsonDecode(body) as Map<String, dynamic>;
      final email = j['email'] as String;
      final id = email.startsWith('a') ? userA : userB;
      final now = DateTime.now();
      out = {
        'access_token': _jwt(id, email),
        'token_type': 'bearer',
        'expires_in': 3600,
        'expires_at': now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
        'refresh_token': 'r-$id',
        'user': {
          'id': id,
          'aud': 'authenticated',
          'role': 'authenticated',
          'email': email,
          'app_metadata': <String, Object>{},
          'user_metadata': <String, Object>{},
          'created_at': now.toIso8601String(),
        },
      };
    } else if (path == '/auth/v1/user' && r.method == 'PUT') {
      final j = jsonDecode(body) as Map<String, dynamic>;
      final next = j['password'] as String?;
      passwordUpdates.add(next ?? '');
      if (user == null) {
        status = 401;
        out = {'code': 'no_authorization', 'msg': 'This endpoint requires a Bearer token'};
      } else if (requireReauth) {
        status = 400;
        out = {
          if (!legacyErrors) 'code': 'reauthentication_needed',
          if (!legacyErrors) 'error_code': 'reauthentication_needed',
          'msg': 'Password update requires reauthentication',
        };
      } else if (failPasswordWith != null) {
        status = failPasswordWith!;
        out = {'msg': 'Internal Server Error'};
      } else if (next == password) {
        status = 422;
        out = {
          if (!legacyErrors) 'code': 'same_password',
          if (!legacyErrors) 'error_code': 'same_password',
          'msg': 'New password should be different from the old password.',
        };
      } else if (next == null || next.length < 6) {
        status = 422;
        out = {
          if (!legacyErrors) 'code': 'weak_password',
          if (!legacyErrors) 'error_code': 'weak_password',
          'msg': 'Password should be at least 6 characters.',
          'weak_password': {
            'reasons': ['length'],
          },
        };
      } else {
        password = next;
        out = {
          'id': user,
          'aud': 'authenticated',
          'role': 'authenticated',
          'email': user == userA ? 'a@trato.test' : 'b@trato.test',
          'app_metadata': <String, Object>{},
          'user_metadata': <String, Object>{},
          'created_at': DateTime.now().toIso8601String(),
        };
      }
    } else if (path == '/auth/v1/logout') {
      status = failLogout ? 503 : 204;
    } else if (path == '/rest/v1/rpc/my_context') {
      out = user == null
          ? {'email': null, 'profile': null, 'company': null}
          : {
              'email': user == userA ? 'a@trato.test' : 'b@trato.test',
              'profile': {'id': user, 'role': 'buyer', 'full_name': 'Usuario', 'locale': 'es'},
              'company': {'id': 'co-$user', 'name': 'Compañía', 'verification': 'none'},
              'unread_messages': 0,
              'unread_notifications': 0,
            };
    } else if (path == '/rest/v1/rpc/send_message') {
      final j = jsonDecode(body) as Map<String, dynamic>;
      sendMessageCalls.add((user ?? '-', j['p_client_id'] as String));
      if (holdSend) {
        status = 503;
        out = {'code': '503', 'message': 'Service Unavailable'};
      } else {
        out = {'id': 'm-${j['p_client_id']}'};
      }
    } else if (path.startsWith('/rest/v1/')) {
      out = <Object>[];
    } else {
      status = 404;
    }
    r.response.statusCode = status;
    if (!legacyErrors) r.response.headers.set('x-supabase-api-version', '2024-01-01');
    if (out != null) {
      r.response.headers.contentType = ContentType.json;
      r.response.write(jsonEncode(out));
    }
    await r.response.close();
  }
}
