import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_events.dart';

class AuthApi {
  AuthApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = baseUrl ?? defaultBaseUrl();

  static const tokenKey = 'qtclass_token';

  final http.Client _client;
  final String baseUrl;

  static String defaultBaseUrl() {
    const String fromEnv = String.fromEnvironment('QTCLASS_AUTH_API_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    // release 构建默认生产网关，避免 CI 变量缺失时回退 localhost（debug 开发默认本地）
    if (kReleaseMode) return 'https://api.quanttide.com/qtcloud-auth';
    return 'http://localhost:8080';
  }

  static Future<String?> token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(tokenKey);
  }

  static Future<bool> hasToken() async {
    final value = await token();
    return value != null && value.isNotEmpty;
  }

  static Future<String?> userId() async {
    final value = await token();
    if (value == null || value.isEmpty) return null;
    final parts = value.split('.');
    if (parts.length < 2) return value;
    try {
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final body = jsonDecode(payload) as Map<String, dynamic>;
      return body['sub'] as String? ??
          body['user_id'] as String? ??
          body['userId'] as String?;
    } on FormatException {
      return value;
    }
  }

  static Future<void> saveToken(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(tokenKey, value);
    AuthEvents.bump();
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(tokenKey);
    AuthEvents.bump();
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    final resp = await _client
        .post(
          Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}/oauth/token'),
          headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {
            'grant_type': 'password',
            'username': username,
            'password': password,
          },
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw AuthApiException(_errorMessage(resp));
    }
    final body =
        jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final accessToken = body['access_token'] as String?;
    if (accessToken == null || accessToken.isEmpty) {
      throw const AuthApiException('登录失败：认证服务未返回 token');
    }
    await saveToken(accessToken);
  }

  String _errorMessage(http.Response resp) {
    try {
      final body =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return body['error_description'] as String? ??
          body['error'] as String? ??
          '登录失败（HTTP ${resp.statusCode}）';
    } on FormatException {
      return '登录失败（HTTP ${resp.statusCode}）';
    }
  }
}

class AuthApiException implements Exception {
  const AuthApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
