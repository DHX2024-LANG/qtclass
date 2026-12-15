import 'dart:io';

import 'package:qtclass_studio/services/course_service.dart';

/// 测试用课程目录：读 `test/fixtures/course_list.json` 注入 [CourseService]。
///
/// 应用不再打包本地课程副本（数据源是 provider `GET /courses`），
/// 测试因此改走 fixture 直读，不走网络与应用资产。
///
/// 同步读（`readAsStringSync`）而非 `await readAsString()`：`testWidgets` 体内
/// await 真实 dart:io Future 不会推进、直接挂死；同步读在 setUpAll /
/// test / testWidgets 三种上下文里都能立即完成。
Future<void> loadCourseFixture() async {
  final raw = File('test/fixtures/course_list.json').readAsStringSync();
  CourseService.loadFromJson(raw);
}
