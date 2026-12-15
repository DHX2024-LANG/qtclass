import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtclass_studio/services/course_content.dart';

const _contentJson = {
  'version': 3,
  'courses': [
    {'id': 'demo-create', 'name': '示例创意', 'slug': 'demo-create'},
  ],
  'lessons': [
    {
      'id': 'lesson-display-1',
      'sourceLessonId': 'lesson-1',
      'name': 'lesson-display-1',
      'course': 'demo-create',
      'content': {
        'id': 'lesson-1',
        'courseId': 'course-1',
        'title': '第一课',
        'description': '课时描述',
        'criteria': ['cri-lesson'],
      },
      'scenes': [
        {
          'id': 'scene-1',
          'lessonId': 'lesson-1',
          'title': '第一步',
          'slug': 'step-1',
          'body': '## 做什么\n\n把文字**视觉化**。',
          'sortOrder': 1,
          'choices': [],
          'criteria': ['cri-scene'],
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
          'title': '课时验收',
          'description': '',
        },
      ],
    },
  ],
};

void main() {
  test('parseContent 解析课程云 LessonContent / Scene / Criterion', () {
    final bundles = CourseContentService.parseContent(_contentJson);
    expect(bundles, hasLength(1));
    final bundle = bundles.single;
    expect(bundle.id, 'lesson-display-1');
    expect(bundle.sourceLessonId, 'lesson-1');
    expect(bundle.content.title, '第一课');
    expect(bundle.content.criteria, ['cri-lesson']);
    expect(bundle.scenes.single.title, '第一步');
    expect(bundle.scenes.single.body, contains('视觉化'));
    expect(bundle.criteria, hasLength(2));
  });

  test('版本不认识时拒收', () {
    expect(
      () => CourseContentService.parseContent({'version': 2, 'lessons': []}),
      throwsA(
        isA<CourseContentException>().having(
          (error) => error.message,
          'message',
          contains('版本不支持'),
        ),
      ),
    );
  });

  test('fetchLesson 按课程云课时 ID 在 /content 里定位', () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), 'https://content.test/content');
      return http.Response(
        jsonEncode(_contentJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final bundle = await CourseContentService.fetchLesson(
      lessonId: 'lesson-1',
      apiUrl: 'https://content.test',
      client: client,
    );
    expect(bundle?.content.id, 'lesson-1');
  });

  test('fetchLesson 找不到课时返回 null，HTTP 失败抛错', () async {
    final ok = MockClient(
      (_) async => http.Response(
        jsonEncode(_contentJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    expect(
      await CourseContentService.fetchLesson(
        lessonId: 'missing',
        apiUrl: 'https://content.test',
        client: ok,
      ),
      isNull,
    );

    final failed = MockClient((_) async => http.Response('', 503));
    expect(
      () => CourseContentService.fetchLesson(
        lessonId: 'lesson-1',
        apiUrl: 'https://content.test',
        client: failed,
      ),
      throwsA(isA<CourseContentException>()),
    );
  });
}
