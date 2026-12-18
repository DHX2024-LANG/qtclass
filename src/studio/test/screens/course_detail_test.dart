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

  testWidgets('课程概要不显示进度与学员 CTA', (tester) async {
    await pumpDetail(tester, 'knowledge-work');
    expect(find.byType(CourseHero), findsOneWidget);
    expect(find.text('📁 入门'), findsOneWidget);
    expect(find.text('查看内容'), findsOneWidget);
    expect(find.text('继续学习'), findsNothing);
    expect(find.text('组队广场'), findsNothing);
    expect(find.textContaining('4 个模块 · ⏱ 1 周 · 86 人在学'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('查看内容进入模块目录，按模块切换课时清单', (tester) async {
    await pumpDetail(tester, 'knowledge-work');
    await tester.tap(find.text('查看内容'));
    await tester.pumpAndSettle();
    expect(find.byType(ModuleDirectory), findsOneWidget);
    expect(find.textContaining('文档即资产'), findsOneWidget);
    expect(find.text('1.1 为什么文档是资产'), findsOneWidget);
    expect(find.text('下一模块'), findsNothing);

    await tester.tap(find.text('模块 3'));
    await tester.pumpAndSettle();
    expect(find.textContaining('知识输出'), findsOneWidget);
    expect(find.text('3.1 从笔记到文章'), findsOneWidget);
  });

  testWidgets('返回课程概要', (tester) async {
    await pumpDetail(tester, 'knowledge-work');
    await tester.tap(find.text('查看内容'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('返回课程概要'));
    await tester.pumpAndSettle();
    expect(find.byType(CourseHero), findsOneWidget);
  });

  testWidgets('生产实习使用 capstone 徽标与元信息', (tester) async {
    await pumpDetail(tester, 'production-internship');
    expect(find.text('🏭 生产实习 · 微型创业'), findsOneWidget);
    expect(find.textContaining('5 个模块'), findsOneWidget);
    expect(find.text('立项维护中'), findsNothing);
  });

  testWidgets('未知课程 ID 显示未找到', (tester) async {
    await pumpDetail(tester, 'nonexistent');
    expect(find.text('未找到该课程'), findsOneWidget);
  });
}
