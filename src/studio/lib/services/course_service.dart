import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import '../models/course.dart';
import 'provider_config.dart';

/// 课程目录服务 — 课程列表与详情的数据源
///
/// 数据源是 provider 的 `GET /courses`（qtclass provider 聚合课程云实体与侧车）。
/// 本服务不打包本地目录副本：拉不到就留空列表，由界面提示，不给半份载荷。
///
/// 与 [CourseData]（播放器单门课数据）解耦：本服务管课程目录，
/// 播放器数据由 `GET /courses/{id}/player` 对应（v0.1 暂用现有 course.json）。
class CourseService {
  /// 课程列表（id → Course），启动时加载
  static Map<String, Course> _courses = const {};

  static List<Course> get all => _courses.values.toList();

  static Course? byId(String id) => _courses[id];

  static bool get loaded => _courses.isNotEmpty;

  /// provider 基址：环境变量优先，否则 release 默认生产网关、debug 默认本地。
  static String defaultBaseUrl() => ProviderConfig.baseUrl;

  /// 加载课程目录：GET `<base>/courses`。[apiUrl] 覆盖基址；
  /// provider 不可用或非 200 时保留空列表，不回退本地副本。
  static Future<void> load({String? apiUrl}) async {
    final base = ProviderConfig.resolveBase(apiUrl);
    if (base.isEmpty) {
      _courses = const {};
      return;
    }
    try {
      final resp = await http
          .get(ProviderConfig.uri('/courses', baseUrl: base))
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) {
        _fromJson(
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>,
        );
        return;
      }
    } catch (_) {
      // provider 不可用：保留空列表，不回退本地副本
    }
    _courses = const {};
  }

  /// 测试注入：用 JSON 文本直接填充目录，不走网络与资产。
  @visibleForTesting
  static void loadFromJson(String raw) {
    _fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static void _fromJson(Map<String, dynamic> json) {
    _courses = {
      for (final c in json['courses'] as List<dynamic>)
        (c as Map<String, dynamic>)['id'] as String: Course.fromJson(c),
    };
  }
}
