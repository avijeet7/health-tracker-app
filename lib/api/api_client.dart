import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

/// Production API. Android builds can override it with
/// `--dart-define=API_BASE=http://10.0.2.2:8080` for a local backend.
const String _defaultApiBase = 'https://209-38-126-154.sslip.io';
const String _apiBaseOverride = String.fromEnvironment('API_BASE');

class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status;
  final String message;

  bool get isUnauthorized => status == 401;

  @override
  String toString() => message;
}

/// Thin JSON client for the health-tracker API.
///
/// On the web the app is served from the same origin as the API, so the browser keeps the
/// HttpOnly session cookie and no token ever touches Dart code. On Android the session token is
/// returned by login/signup and kept in the Android Keystore via flutter_secure_storage.
class ApiClient {
  ApiClient({http.Client? httpClient, FlutterSecureStorage? storage})
      : _http = httpClient ?? http.Client(),
        _storage = storage ?? const FlutterSecureStorage();

  final http.Client _http;
  final FlutterSecureStorage _storage;
  static const _tokenKey = 'session_token';

  String? _token;
  void Function()? onUnauthorized;

  /// Web uses relative URLs (same origin); native apps talk to the configured server.
  Uri _uri(String path, [Map<String, String>? query]) {
    if (kIsWeb && _apiBaseOverride.isEmpty) {
      // From the origin only: the page's own path and query (e.g. ?from=…) must not leak in.
      return Uri.parse(Uri.base.origin).replace(path: path, queryParameters: query);
    }
    final base = _apiBaseOverride.isNotEmpty ? _apiBaseOverride : _defaultApiBase;
    return Uri.parse(base).replace(path: path, queryParameters: query);
  }

  /// Origin the app talks to, for display (e.g. on the pairing screen).
  String get serverOrigin => kIsWeb && _apiBaseOverride.isEmpty
      ? Uri.base.origin
      : (_apiBaseOverride.isNotEmpty ? _apiBaseOverride : _defaultApiBase);

  Future<void> loadToken() async {
    if (kIsWeb) return;
    try {
      _token = await _storage.read(key: _tokenKey);
    } catch (_) {
      _token = null; // keystore reset (e.g. restored backup): treat as logged out
    }
  }

  Future<void> _saveToken(String? token) async {
    _token = token;
    if (kIsWeb) return;
    if (token == null) {
      await _storage.delete(key: _tokenKey);
    } else {
      await _storage.write(key: _tokenKey, value: token);
    }
  }

  bool get hasToken => kIsWeb || _token != null;

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Future<dynamic> _send(String method, String path,
      {Object? body, Map<String, String>? query, bool notifyUnauthorized = true}) async {
    final req = http.Request(method, _uri(path, query))..headers.addAll(_headers);
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 20)));
    } catch (_) {
      throw ApiException(0, "Can't reach the server. Check your connection and try again.");
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(res.body);
    }
    String msg = 'Something went wrong (${res.statusCode}).';
    try {
      final m = jsonDecode(res.body);
      if (m is Map && m['error'] is String) msg = m['error'] as String;
    } catch (_) {}
    if (res.statusCode == 401 && notifyUnauthorized) onUnauthorized?.call();
    throw ApiException(res.statusCode, msg);
  }

  // ---- auth ----

  Future<User> login(String login, String password) => _auth('/v1/auth/login', {'login': login, 'password': password});

  Future<User> signup(String username, String email, String password) =>
      _auth('/v1/auth/signup', {'username': username, 'email': email, 'password': password});

  Future<User> _auth(String path, Map<String, String> fields) async {
    final res = await _send('POST', path,
        body: {...fields, if (!kIsWeb) 'client': 'app'}, notifyUnauthorized: false) as Map<String, dynamic>;
    if (!kIsWeb) await _saveToken(res['token'] as String?);
    return User.fromJson(res['user'] as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await _send('POST', '/v1/auth/logout', notifyUnauthorized: false);
    } catch (_) {
      // Logging out locally matters more than telling the server.
    }
    await _saveToken(null);
  }

  Future<void> clearLocalSession() => _saveToken(null);

  Future<void> forgotPassword(String email) => _send('POST', '/v1/auth/forgot', body: {'email': email});

  Future<bool> resetTokenValid(String token) async {
    final res = await _send('POST', '/v1/auth/reset/check', body: {'token': token}) as Map<String, dynamic>;
    return res['valid'] == true;
  }

  Future<void> resetPassword(String token, String password) =>
      _send('POST', '/v1/auth/reset', body: {'token': token, 'password': password});

  Future<User> me() async => User.fromJson(await _send('GET', '/v1/me') as Map<String, dynamic>);

  Future<void> changePassword(String current, String password) =>
      _send('POST', '/v1/me/password', body: {'current': current, 'password': password});

  Future<void> deleteAccount(String password) async {
    await _send('DELETE', '/v1/me', body: {'password': password});
    await _saveToken(null);
  }

  // ---- devices ----

  Future<List<Device>> devices() async {
    final res = await _send('GET', '/v1/devices') as Map<String, dynamic>;
    return (res['devices'] as List).map((d) => Device.fromJson(d as Map<String, dynamic>)).toList();
  }

  Future<String> claimDevice(String code) async {
    final res = await _send('POST', '/v1/devices/claim', body: {'code': code}) as Map<String, dynamic>;
    return res['name'] as String;
  }

  Future<void> revokeDevice(int id) => _send('DELETE', '/v1/devices/$id');

  // ---- data ----

  Future<List<TypeSummary>> summary() async {
    final res = await _send('GET', '/v1/summary') as Map<String, dynamic>;
    return (res['types'] as List).map((t) => TypeSummary.fromJson(t as Map<String, dynamic>)).toList();
  }

  Future<List<SeriesPoint>> series(String type, DateTime from, DateTime to, {int? bucketSeconds}) async {
    final res = await _send('GET', '/v1/series', query: {
      'type': type,
      'from': from.toUtc().toIso8601String(),
      'to': to.toUtc().toIso8601String(),
      if (bucketSeconds != null) 'bucket': '$bucketSeconds',
    }) as Map<String, dynamic>;
    return (res['points'] as List).map((p) => SeriesPoint.fromJson(p as Map<String, dynamic>)).toList();
  }

  Future<List<DailyValue>> daily(String type, {required String agg, int days = 30, String? tz}) async {
    final res = await _send('GET', '/v1/daily', query: {
      'type': type,
      'agg': agg,
      'days': '$days',
      'tz': ?tz,
    }) as Map<String, dynamic>;
    return (res['days'] as List).map((d) => DailyValue.fromJson(d as Map<String, dynamic>)).toList();
  }

  Future<List<Sample>> samples(String type, {DateTime? from, DateTime? to, int limit = 1000}) async {
    final res = await _send('GET', '/v1/metrics', query: {
      'type': type,
      if (from != null) 'from': from.toUtc().toIso8601String(),
      if (to != null) 'to': to.toUtc().toIso8601String(),
      'limit': '$limit',
    }) as Map<String, dynamic>;
    return (res['samples'] as List).map((s) => Sample.fromJson(s as Map<String, dynamic>)).toList();
  }
}
