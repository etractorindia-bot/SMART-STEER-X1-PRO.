import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'firestore_codec.dart';

/// Firebase project settings, injected at build time:
/// `flutter build apk --dart-define=FB_API_KEY=... --dart-define=FB_PROJECT_ID=...`
class CloudConfig {
  static const String apiKey = String.fromEnvironment('FB_API_KEY');
  static const String projectId = String.fromEnvironment('FB_PROJECT_ID');
  static bool get enabled => apiKey.isNotEmpty && projectId.isNotEmpty;
}

class CloudException implements Exception {
  CloudException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => message;
}

class AuthSession {
  AuthSession({
    required this.uid,
    required this.email,
    required this.idToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  final String uid;
  final String email;
  String idToken;
  String refreshToken;
  DateTime expiresAt;

  Map<String, String> toJson() => {
        'uid': uid,
        'email': email,
        'idToken': idToken,
        'refreshToken': refreshToken,
        'expiresAt': expiresAt.toIso8601String(),
      };

  static AuthSession? fromJson(Map<String, dynamic> j) {
    final uid = j['uid'], refresh = j['refreshToken'];
    if (uid is! String || refresh is! String) return null;
    return AuthSession(
      uid: uid,
      email: (j['email'] as String?) ?? '',
      idToken: (j['idToken'] as String?) ?? '',
      refreshToken: refresh,
      expiresAt: DateTime.tryParse('${j['expiresAt']}') ?? DateTime(2000),
    );
  }
}

/// A Firestore document: its id and decoded fields.
class Doc {
  Doc(this.id, this.data);
  final String id;
  final Map<String, Object?> data;
}

/// Minimal Firebase Auth + Firestore REST client (no native plugins needed).
class FirebaseRest {
  FirebaseRest({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  AuthSession? session;
  static const _timeout = Duration(seconds: 15);

  String get _docsBase =>
      'https://firestore.googleapis.com/v1/projects/${CloudConfig.projectId}/databases/(default)/documents';

  // ------------------------------------------------------------------- auth

  Future<AuthSession> signIn(String email, String password) =>
      _authCall('accounts:signInWithPassword', email, password);

  Future<AuthSession> signUp(String email, String password) =>
      _authCall('accounts:signUp', email, password);

  Future<AuthSession> _authCall(String op, String email, String password) async {
    final res = await _send(() => _http.post(
          Uri.parse('https://identitytoolkit.googleapis.com/v1/$op?key=${CloudConfig.apiKey}'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            'returnSecureToken': true,
          }),
        ));
    final j = _json(res);
    if (res.statusCode != 200) throw CloudException(_authError(j), status: res.statusCode);
    final s = AuthSession(
      uid: j['localId'] as String,
      email: (j['email'] as String?) ?? email.trim(),
      idToken: j['idToken'] as String,
      refreshToken: j['refreshToken'] as String,
      expiresAt: DateTime.now().add(Duration(seconds: int.tryParse('${j['expiresIn']}') ?? 3600)),
    );
    session = s;
    return s;
  }

  /// Deletes the signed-in login. Firebase needs a recent sign-in for this.
  Future<void> deleteLogin() async {
    final s = session;
    if (s == null) throw CloudException('Not signed in');
    final res = await _send(() => _http.post(
          Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:delete?key=${CloudConfig.apiKey}'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'idToken': s.idToken}),
        ));
    if (res.statusCode != 200) throw CloudException(_authError(_json(res)), status: res.statusCode);
  }

  Future<void> _refresh() async {
    final s = session;
    if (s == null) throw CloudException('Not signed in');
    final res = await _send(() => _http.post(
          Uri.parse('https://securetoken.googleapis.com/v1/token?key=${CloudConfig.apiKey}'),
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
          body: 'grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(s.refreshToken)}',
        ));
    final j = _json(res);
    if (res.statusCode != 200) {
      throw CloudException('Session expired — please sign in again', status: res.statusCode);
    }
    s
      ..idToken = j['id_token'] as String
      ..refreshToken = j['refresh_token'] as String
      ..expiresAt = DateTime.now()
          .add(Duration(seconds: int.tryParse('${j['expires_in']}') ?? 3600));
  }

  Future<Map<String, String>> _authHeaders() async {
    final s = session;
    if (s == null) throw CloudException('Not signed in');
    if (DateTime.now().isAfter(s.expiresAt.subtract(const Duration(minutes: 2)))) {
      await _refresh();
    }
    return {
      'Authorization': 'Bearer ${session!.idToken}',
      'Content-Type': 'application/json',
    };
  }

  // -------------------------------------------------------------- firestore

  Future<Doc?> getDoc(String path) async {
    final res = await _authed((h) => _http.get(Uri.parse('$_docsBase/$path'), headers: h));
    if (res.statusCode == 404) return null;
    final j = _checked(res);
    return _toDoc(j);
  }

  /// Creates a document with an auto id; returns the new id.
  Future<String> create(String collection, Map<String, Object?> data) async {
    final res = await _authed((h) => _http.post(
          Uri.parse('$_docsBase/$collection'),
          headers: h,
          body: jsonEncode({'fields': encodeFields(data)}),
        ));
    return _toDoc(_checked(res)).id;
  }

  /// Writes [data]. With [mask] only those fields change (others kept);
  /// without it the whole document is replaced or created.
  Future<void> patch(String path, Map<String, Object?> data, {List<String>? mask}) async {
    final query = mask == null
        ? ''
        : '?${mask.map((f) => 'updateMask.fieldPaths=${Uri.encodeQueryComponent(f)}').join('&')}';
    final res = await _authed((h) => _http.patch(
          Uri.parse('$_docsBase/$path$query'),
          headers: h,
          body: jsonEncode({'fields': encodeFields(data)}),
        ));
    _checked(res);
  }

  Future<void> delete(String path) async =>
      _checked(await _authed((h) => _http.delete(Uri.parse('$_docsBase/$path'), headers: h)));

  /// First page of the documents directly under [path].
  Future<List<Doc>> list(String path) async {
    final res = await _authed(
        (h) => _http.get(Uri.parse('$_docsBase/$path?pageSize=100'), headers: h));
    final docs = _checked(res)['documents'];
    return [
      if (docs is List)
        for (final d in docs) _toDoc(d as Map<String, dynamic>),
    ];
  }

  /// Documents in [collection] where [field] == [value].
  Future<List<Doc>> whereEquals(String collection, String field, Object? value) async {
    final res = await _authed((h) => _http.post(
          Uri.parse('$_docsBase:runQuery'),
          headers: h,
          body: jsonEncode({
            'structuredQuery': {
              'from': [
                {'collectionId': collection},
              ],
              'where': {
                'fieldFilter': {
                  'field': {'fieldPath': field},
                  'op': 'EQUAL',
                  'value': encodeValue(value),
                },
              },
              'limit': 500,
            },
          }),
        ));
    if (res.statusCode != 200) _checked(res);
    final rows = jsonDecode(res.body) as List<dynamic>;
    return [
      for (final r in rows)
        if ((r as Map<String, dynamic>)['document'] != null)
          _toDoc(r['document'] as Map<String, dynamic>),
    ];
  }

  // ---------------------------------------------------------------- helpers

  Future<http.Response> _authed(
      Future<http.Response> Function(Map<String, String> headers) call) async {
    var res = await _send(() async => call(await _authHeaders()));
    if (res.statusCode == 401) {
      await _refresh();
      res = await _send(() async => call(await _authHeaders()));
    }
    return res;
  }

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(_timeout);
    } on CloudException {
      rethrow;
    } on TimeoutException {
      throw CloudException('Server not responding — check internet');
    } catch (_) {
      throw CloudException('No internet connection');
    }
  }

  Map<String, dynamic> _json(http.Response res) {
    try {
      final v = jsonDecode(res.body);
      return v is Map<String, dynamic> ? v : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Map<String, dynamic> _checked(http.Response res) {
    final j = _json(res);
    if (res.statusCode >= 200 && res.statusCode < 300) return j;
    final err = j['error'];
    final msg = err is Map<String, dynamic> ? '${err['message']}' : 'HTTP ${res.statusCode}';
    if (res.statusCode == 403) {
      throw CloudException('Permission denied ($msg)', status: 403);
    }
    throw CloudException(msg, status: res.statusCode);
  }

  Doc _toDoc(Map<String, dynamic> j) {
    final name = j['name'] as String;
    final fields = j['fields'];
    return Doc(
      name.substring(name.lastIndexOf('/') + 1),
      fields == null ? <String, Object?>{} : decodeFields(fields as Map<String, dynamic>),
    );
  }

  static String _authError(Map<String, dynamic> j) {
    final err = j['error'];
    final code = err is Map<String, dynamic> ? '${err['message']}' : '';
    if (code.startsWith('INVALID_LOGIN_CREDENTIALS') ||
        code.startsWith('INVALID_PASSWORD') ||
        code.startsWith('EMAIL_NOT_FOUND')) {
      return 'Wrong email or password';
    }
    if (code.startsWith('EMAIL_EXISTS')) return 'An account with this email already exists';
    if (code.startsWith('WEAK_PASSWORD')) return 'Password must be at least 6 characters';
    if (code.startsWith('INVALID_EMAIL')) return 'Email address is not valid';
    if (code.startsWith('TOO_MANY_ATTEMPTS')) return 'Too many attempts — try again later';
    if (code.startsWith('USER_DISABLED')) return 'This account is disabled';
    return code.isEmpty ? 'Sign-in failed' : code;
  }
}
