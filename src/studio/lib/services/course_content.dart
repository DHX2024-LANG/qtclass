/// 课堂课时内容：从 qtclass provider `GET /content` 读取课程云课时内容实体
/// （`LessonContent / Scene / Criterion`），类型由 `quanttide_course` 标准库提供。
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:quanttide_course/quanttide_course.dart' as qc;

import 'course_service.dart';

/// 内容契约不匹配或载荷形状不对时的错误。
class CourseContentException implements Exception {
  final String message;

  const CourseContentException(this.message);

  @override
  String toString() => message;
}

/// 一个课堂课时的课程云内容。
class LessonContentBundle {
  /// 课堂课时自身标识（`/content` 的 `lessons[].id`）
  final String id;

  /// 课程云课时 ID（`sourceLessonId`）；课堂自主编排的课时可为空
  final String? sourceLessonId;

  /// 所属课程键
  final String course;

  final qc.LessonContent content;
  final List<qc.Scene> scenes;
  final List<qc.Criterion> criteria;

  const LessonContentBundle({
    required this.id,
    this.sourceLessonId,
    required this.course,
    required this.content,
    required this.scenes,
    required this.criteria,
  });

  /// 这条内容是否对应 Studio 目录里的课时（优先按课程云课时 ID 匹配）。
  bool matches(String lessonId) =>
      content.id == lessonId || sourceLessonId == lessonId || id == lessonId;
}

class CourseContentService {
  /// 当前支持的 `/content` 契约版本。
  static const int supportedVersion = 3;

  /// 取 `/content` 并按课时定位；课时不在载荷里返回 null。
  static Future<LessonContentBundle?> fetchLesson({
    required String lessonId,
    String? apiUrl,
    http.Client? client,
  }) async {
    final base = (apiUrl != null && apiUrl.isNotEmpty)
        ? apiUrl
        : CourseService.defaultBaseUrl();
    final uri = Uri.parse('${base.replaceFirst(RegExp(r'/$'), '')}/content');
    final resp = await (client?.get(uri) ?? http.get(uri)).timeout(
      const Duration(seconds: 30),
    );
    if (resp.statusCode != 200) {
      throw CourseContentException('内容服务返回 HTTP ${resp.statusCode}');
    }
    final bundles = parseContent(jsonDecode(utf8.decode(resp.bodyBytes)));
    for (final bundle in bundles) {
      if (bundle.matches(lessonId)) return bundle;
    }
    return null;
  }

  /// 解析 `/content` 载荷（当前 version 3），只取课程云内容相关字段。
  static List<LessonContentBundle> parseContent(Object? data) {
    if (data is! Map) {
      throw const CourseContentException('内容载荷格式不对');
    }
    final version = data['version'];
    if (version != supportedVersion) {
      throw CourseContentException('内容契约版本不支持：$version');
    }
    final rawLessons = data['lessons'];
    if (rawLessons is! List) {
      throw const CourseContentException('内容载荷缺少 lessons');
    }
    return rawLessons.map((item) {
      if (item is! Map) {
        throw const CourseContentException('内容载荷格式不对');
      }
      final rawContent = item['content'];
      if (rawContent is! Map) {
        throw const CourseContentException('课时缺少 content');
      }
      final rawScenes = item['scenes'];
      final rawCriteria = item['criteria'];
      if (rawScenes is! List || rawCriteria is! List) {
        throw const CourseContentException('课时缺少 scenes 或 criteria');
      }
      return LessonContentBundle(
        id: item['id'] as String? ?? '',
        sourceLessonId: item['sourceLessonId'] as String?,
        course: item['course'] as String? ?? '',
        content: qc.LessonContent.fromJson(
          Map<String, dynamic>.from(rawContent),
        ),
        scenes: rawScenes
            .map(
              (scene) => qc.Scene.fromJson(
                Map<String, dynamic>.from(scene as Map),
              ),
            )
            .toList(),
        criteria: rawCriteria
            .map(
              (criterion) => qc.Criterion.fromJson(
                Map<String, dynamic>.from(criterion as Map),
              ),
            )
            .toList(),
      );
    }).toList();
  }
}
