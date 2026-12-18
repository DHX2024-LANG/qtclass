import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtclass_studio/screens/course_detail_screen.dart';
import 'package:qtclass_studio/widgets/course/course_hero.dart';
import 'package:qtclass_studio/widgets/course/module_directory.dart';

import '../course_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadCourseFixture();
  });

  Future<void> pumpDetail(WidgetTester tester, String courseId) async {
    await tester.pumpWidget(
      MaterialApp(home: CourseDetailScreen(courseId: courseId)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('课程概要与模块目录合并在同一页面', (tester) async {
    await pumpDetail(tester, 'knowledge-work');
    expect(find.text('课程 / 知识工作'), findsOneWidget);
    expect(find.text('课程概要与内容目录'), findsOneWidget);
    expect(find.text('返回课程列表'), findsOneWidget);
    expect(find.byType(CourseHero), findsOneWidget);
    expect(find.byType(ModuleDirectory), findsOneWidget);
    expect(find.text('课程内容'), findsOneWidget);
    expect(find.text('查看内容'), findsNothing);
    expect(find.text('返回课程概要'), findsNothing);
    expect(find.text('继续学习'), findsNothing);
    expect(find.text('组队广场'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('课程概要展示标签、描述与元信息', (tester) async {
    await pumpDetail(tester, 'knowledge-work');
    expect(find.text('入门'), findsOneWidget);
    expect(find.text('从整理文档开始，建立高效知识工作流。'), findsOneWidget);
    expect(find.textContaining('4 个模块 / 1 周 / 86 人在学'), findsOneWidget);
  });

  testWidgets('按模块切换课时清单', (tester) async {
    await pumpDetail(tester, 'knowledge-work');
    expect(find.textContaining('文档即资产'), findsOneWidget);
    expect(find.text('1.1 为什么文档是资产'), findsOneWidget);
    expect(find.text('下一模块'), findsNothing);

    await tester.tap(find.text('模块 3'));
    await tester.pumpAndSettle();
    expect(find.textContaining('知识输出'), findsOneWidget);
    expect(find.text('3.1 从笔记到文章'), findsOneWidget);
  });

  testWidgets('生产实习使用 capstone 徽标与元信息', (tester) async {
    await pumpDetail(tester, 'production-internship');
    expect(find.text('生产实习 · 微型创业'), findsOneWidget);
    expect(find.textContaining('5 个模块'), findsOneWidget);
    expect(find.text('立项维护中'), findsNothing);
  });

  testWidgets('未知课程 ID 显示未找到', (tester) async {
    await pumpDetail(tester, 'nonexistent');
    expect(find.text('未找到该课程'), findsOneWidget);
  });
}
