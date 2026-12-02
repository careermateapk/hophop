import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Server address, set at build time (api_base.txt).
const apiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://hophop.aggarwal97kajal.workers.dev');

/// "admin" builds the HopHop Admin app.
const appKind = String.fromEnvironment('APP', defaultValue: 'user');
bool get isAdminApp => appKind == 'admin';

class ApiError implements Exception {
  final String message;
  final String code;
  final int status;
  ApiError(this.message, {this.code = 'ERROR', this.status = 0});
  @override
  String toString() => message;
}

class Api {
  Api._();
  static const _store = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
  static String? token;
  static void Function()? onLoggedOut;

  static Future<void> load() async {
    try {
      token = await _store.read(key: isAdminApp ? 'admin_token' : 'token');
    } catch (_) {
      token = null;
    }
  }

  static Future<void> saveToken(String? t) async {
    token = t;
    final k = isAdminApp ? 'admin_token' : 'token';
    try {
      if (t == null) {
        await _store.delete(key: k);
      } else {
        await _store.write(key: k, value: t);
      }
    } catch (_) {}
  }

  static Map<String, String> get headers => {
        'content-type': 'application/json',
        if (token != null) 'authorization': 'Bearer $token',
        if (isAdminApp) 'x-hh-client': 'admin',
      };

  /// Headers for loading pictures from the server.
  static Map<String, String> get imageHeaders => {if (token != null) 'authorization': 'Bearer $token'};

  static String fileUrl(String path) => path.startsWith('http') ? path : '$apiBase$path';

  static Future<dynamic> get(String path) => _send('GET', path);
  static Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send('POST', path, body ?? {});
  static Future<dynamic> put(String path, [Map<String, dynamic>? body]) => _send('PUT', path, body ?? {});
  static Future<dynamic> delete(String path) => _send('DELETE', path);

  static Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final uri = Uri.parse('$apiBase/api$path');
    http.Response res;
    try {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) req.body = jsonEncode(body);
      final streamed = await req.send().timeout(const Duration(seconds: 25));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiError('Internet is slow. Please try again', code: 'TIMEOUT');
    } catch (_) {
      throw ApiError('No internet connection. Please check and try again', code: 'OFFLINE');
    }
    dynamic data;
    try {
      data = res.body.isEmpty ? {} : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = {};
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    final msg = data is Map && data['error'] is String ? data['error'] as String : 'Something went wrong (${res.statusCode})';
    final code = data is Map && data['code'] is String ? data['code'] as String : 'ERROR';
    if (res.statusCode == 401 && token != null) {
      await saveToken(null);
      onLoggedOut?.call();
    }
    throw ApiError(msg, code: code, status: res.statusCode);
  }
}
