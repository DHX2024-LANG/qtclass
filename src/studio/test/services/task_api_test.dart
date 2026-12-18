import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtclass_studio/services/task_api.dart';

void main() {
  group('TaskApi', () {
    test('fetch 解析 GET /tasks 的任务清单', () async {
      late http.Request seen;
      final client = MockClient((req) async {
        seen = req;
        return http.Response(
          jsonEncode({
            'tasks': [
              {
                'slug': 'sample-task-1',
                'title': '示例任务一',
                'description': '示例任务一摘要',
                'detail': {'business': '示例业务'},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final tasks = await TaskApi(
        client: client,
        baseUrl: 'http://gw/qtclass',
      ).fetch();

      expect(seen.url.path, '/qtclass/tasks');
      expect(tasks, hasLength(1));
      expect(tasks.single.id, 'sample-task-1');
      expect(tasks.single.title, '示例任务一');
      expect(tasks.single.description, '示例任务一摘要');
    });

    test('空列表是合法结果', () async {
      final client = MockClient(
        (_) async => http.Response('{"tasks":[]}', 200),
      );
      expect(
        await TaskApi(client: client, baseUrl: 'https://x.test').fetch(),
        isEmpty,
      );
    });

    test('非 200 与坏载荷都报错', () async {
      final failed = MockClient((_) async => http.Response('', 503));
      await expectLater(
        TaskApi(client: failed, baseUrl: 'https://x.test').fetch(),
        throwsA(isA<TaskApiException>().having((e) => e.status, 'status', 503)),
      );

      final bad = MockClient((_) async => http.Response('[]', 200));
      await expectLater(
        TaskApi(client: bad, baseUrl: 'https://x.test').fetch(),
        throwsA(isA<TaskApiException>()),
      );
    });
  });
}
