import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/practice_task.dart';
import 'provider_config.dart';

/// 众包任务数据源：`GET /tasks`（provider，公开只读）。
///
/// 与 `/content` 的 `tasks` 同形（slug / title / description / detail），
/// 不含学员进度；任务交付读数另算。
class TaskApi {
  TaskApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = ProviderConfig.resolveBase(baseUrl);

  final http.Client _client;
  final String baseUrl;

  Future<List<PracticeTask>> fetch() async {
    final resp = await _client
        .get(ProviderConfig.uri('/tasks', baseUrl: baseUrl))
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw TaskApiException(
        '任务清单加载失败（HTTP ${resp.statusCode}）',
        resp.statusCode,
      );
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is! Map || data['tasks'] is! List) {
      throw const TaskApiException('任务载荷格式不对');
    }
    return [
      for (final item in data['tasks'] as List)
        if (item is Map) PracticeTask.fromJson(Map<String, dynamic>.from(item)),
    ];
  }
}

class TaskApiException implements Exception {
  const TaskApiException(this.message, [this.status = 0]);

  final String message;
  final int status;

  @override
  String toString() => message;
}
