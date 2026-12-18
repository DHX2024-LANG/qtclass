import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/enrollment.dart';
import 'auth_api.dart';
import 'provider_config.dart';

/// 报名后台数据源：`GET /admin/enrollments`（provider，需身份云 role=admin）。
///
/// 本服务不做授权判断——403 就是「当前账号不是管理员」，原样抛给界面提示，
/// 别在客户端自己认定谁是管理员。
class EnrollmentApi {
  EnrollmentApi({
    http.Client? client,
    String? baseUrl,
    Future<String?> Function()? tokenProvider,
  }) : _client = client ?? http.Client(),
       _tokenProvider = tokenProvider ?? AuthApi.token,
       baseUrl = ProviderConfig.resolveBase(baseUrl);

  final http.Client _client;
  final Future<String?> Function() _tokenProvider;
  final String baseUrl;

  static String defaultBaseUrl() => ProviderConfig.baseUrl;

  /// 取报名视图。可选 [cohortId] 只取该班明细（counts 不受影响）。
  Future<EnrollmentBoard> fetch({String? cohortId}) async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) {
      throw const EnrollmentApiException('未登录：报名数据需要管理员账号', 401);
    }
    final uri = ProviderConfig.uri(
      '/admin/enrollments',
      baseUrl: baseUrl,
      query: cohortId == null ? null : {'cohortId': cohortId},
    );
    final resp = await _client
        .get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));

    if (resp.statusCode == 401) {
      throw const EnrollmentApiException('登录已失效，请重新登录', 401);
    }
    if (resp.statusCode == 403) {
      throw const EnrollmentApiException('当前账号不是管理员，看不到报名数据', 403);
    }
    if (resp.statusCode != 200) {
      throw EnrollmentApiException(
        '报名数据加载失败（HTTP ${resp.statusCode}）',
        resp.statusCode,
      );
    }

    final body =
        jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final rows = (body['enrollments'] as List<dynamic>? ?? const [])
        .map((e) => Enrollment.fromJson(e as Map<String, dynamic>))
        .toList();
    final counts = <String, int>{
      for (final entry
          in (body['counts'] as Map<String, dynamic>? ?? const {}).entries)
        entry.key: (entry.value as num).toInt(),
    };
    return EnrollmentBoard(rows: rows, counts: counts);
  }
}

class EnrollmentApiException implements Exception {
  const EnrollmentApiException(this.message, this.status);

  final String message;
  final int status;

  bool get needsAdmin => status == 403;
  bool get needsLogin => status == 401;

  @override
  String toString() => message;
}
