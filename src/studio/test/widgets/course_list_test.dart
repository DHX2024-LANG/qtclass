import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtclass_studio/screens/course_list_screen.dart';
import 'package:qtclass_studio/services/course_service.dart';
import 'package:qtclass_studio/widgets/course/course_card.dart';
import 'package:qtclass_studio/widgets/course/course_hero.dart';
import 'package:qtclass_studio/widgets/course/difficulty_badge.dart';

import '../course_fixture.dart';

Future<void> _noop() async {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadCourseFixture();
  });

  testWidgets('CourseService 加载 5 门课', (tester) async {
    expect(CourseService.all, hasLength(5));
    final names = [for (final c in CourseService.all) c.name];
    expect(names, ['知识工作', 'AI编程', '大数据导论', '数据工程', '生产实习']);
  });

  testWidgets('难度标签渲染 4 种变体', (tester) async {
    for (final (badgeClass, label) in [
      ('beginner', '入门'),
      ('intermediate', '进阶'),
      ('advanced', '高阶'),
      ('capstone', '生产实习 · 微型创业'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DifficultyBadge(label: label, badgeClass: badgeClass),
          ),
        ),
      );
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('课程卡片显示名称/描述/难度，不显示编号', (tester) async {
    final course = CourseService.byId('knowledge-work')!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CourseCard(course: course, onTap: () {}),
        ),
      ),
    );
    expect(find.text('📁 知识工作'), findsOneWidget);
    expect(find.textContaining('从整理文档开始'), findsOneWidget);
    expect(find.text('入门'), findsOneWidget);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('课程列表页渲染 5 张卡片，无宣传 Hero 与编号', (tester) async {
    await tester.pumpWidget(MaterialApp(home: CourseListScreen(loader: _noop)));
    await tester.pumpAndSettle();
    expect(find.text('课程'), findsOneWidget);
    expect(find.byType(CourseCard), findsNWidgets(5));
    expect(find.text('量潮课堂 · 实训基地'), findsNothing);
    expect(find.textContaining('成长阶梯'), findsNothing);
    expect(find.text('工作台'), findsNothing);
  });

  testWidgets('点击课程卡片进入课程概要', (tester) async {
    await tester.pumpWidget(MaterialApp(home: CourseListScreen(loader: _noop)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('📁 知识工作'));
    await tester.pumpAndSettle();
    expect(find.byType(CourseHero), findsOneWidget);
  });

  testWidgets('加载失败给错误与重新加载', (tester) async {
    var calls = 0;
    Future<void> flaky() async {
      calls++;
      if (calls == 1) {
        throw const CourseServiceException('课程加载失败（HTTP 503）');
      }
    }

    await tester.pumpWidget(MaterialApp(home: CourseListScreen(loader: flaky)));
    await tester.pumpAndSettle();
    expect(find.textContaining('HTTP 503'), findsOneWidget);

    await tester.tap(find.text('重新加载'));
    await tester.pumpAndSettle();
    expect(find.byType(CourseCard), findsNWidgets(5));
    expect(calls, 2);
  });

  testWidgets('目录为空时提示还没有课程', (tester) async {
    CourseService.loadFromJson('{"courses": []}');
    await tester.pumpWidget(MaterialApp(home: CourseListScreen(loader: _noop)));
    await tester.pumpAndSettle();
    expect(find.text('还没有课程'), findsOneWidget);
    await loadCourseFixture();
  });
}
