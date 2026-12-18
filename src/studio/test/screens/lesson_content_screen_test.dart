import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtclass_studio/screens/lesson_content_screen.dart';

const _contentJson = {
  'version': 3,
  'lessons': [
    {
      'id': 'lesson-display-1',
      'sourceLessonId': 'lesson-1',
      'course': 'demo-create',
      'content': {
        'id': 'lesson-1',
        'courseId': 'course-1',
        'title': '第一课',
        'description': '走通一条产线。',
        'method': 'real-world',
        'onFail': '按救援重做',
        'criteria': ['cri-lesson'],
      },
      'scenes': [
        {
          'id': 'scene-1',
          'lessonId': 'lesson-1',
          'title': '第一步',
          'slug': 'step-1',
          'body': '把文字**视觉化**。',
          'sortOrder': 1,
          'verifyTip': '能看到画面',
          'fallback': {'title': '片段太长', 'description': '先截取一个片段'},
          'choices': [],
          'criteria': ['cri-scene'],
        },
        {
          'id': 'scene-2',
          'lessonId': 'lesson-1',
          'title': '第二步',
          'slug': 'step-2',
          'body': '一个镜头一屏。',
          'sortOrder': 2,
          'choices': [],
        },
      ],
      'criteria': [
        {
          'id': 'cri-scene',
          'lessonId': 'lesson-1',
          'sceneId': 'scene-1',
          'title': '场景验收',
          'description': '',
        },
        {
          'id': 'cri-lesson',
          'lessonId': 'lesson-1',
          'title': '交出草稿',
          'description': '',
        },
      ],
    },
  ],
};

void main() {
  Widget app(http.Client client) => MaterialApp(
    home: LessonContentScreen(
      courseId: 'demo-create',
      lessonId: 'lesson-1',
      lessonTitle: '第一课',
      contentApiUrl: 'https://content.test',
      client: client,
    ),
  );

  testWidgets('预览课时正文与场景，走完进入验收并可返回课时', (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode(_contentJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await tester.pumpWidget(app(client));
    await tester.pumpAndSettle();

    expect(find.text('第一课'), findsWidgets);
    expect(find.text('走通一条产线。'), findsOneWidget);
    expect(find.text('第 1 / 2 步'), findsOneWidget);
    expect(find.textContaining('第一步'), findsWidgets);
    expect(find.text('做完怎么确认：能看到画面'), findsOneWidget);
    expect(find.textContaining('片段太长'), findsOneWidget);
    expect(find.text('• 场景验收'), findsOneWidget);
    expect(find.text('返回课程'), findsOneWidget);
    expect(find.text('上一步'), findsOneWidget);

    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    expect(find.textContaining('第二步'), findsWidgets);
    expect(find.text('第 2 / 2 步'), findsOneWidget);

    await tester.tap(find.text('下一步'));
    await tester.pumpAndSettle();
    expect(find.text('这一课怎么算做完'), findsOneWidget);
    expect(find.text('• 交出草稿'), findsOneWidget);
    expect(find.text('判定方式：real-world'), findsOneWidget);
    expect(find.text('从头再看一遍'), findsNothing);
    expect(find.text('返回课时'), findsNWidgets(2));

    await tester.tap(find.widgetWithText(OutlinedButton, '返回课时'));
    await tester.pumpAndSettle();
    expect(find.textContaining('第一步'), findsWidgets);
    expect(find.text('第 1 / 2 步'), findsOneWidget);
  });

  testWidgets('服务不可用时提示并可重试', (tester) async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      if (calls == 1) return http.Response('', 503);
      return http.Response(
        jsonEncode(_contentJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    await tester.pumpWidget(app(client));
    await tester.pumpAndSettle();

    expect(find.textContaining('HTTP 503'), findsOneWidget);
    await tester.tap(find.text('重新加载'));
    await tester.pumpAndSettle();
    expect(find.textContaining('第一步'), findsWidgets);
  });

  testWidgets('点击场景导航可直接切换场景', (tester) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode(_contentJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await tester.pumpWidget(app(client));
    await tester.pumpAndSettle();

    await tester.tap(find.text('2. 第二步'));
    await tester.pumpAndSettle();
    expect(find.text('第 2 / 2 步'), findsOneWidget);
  });
}
