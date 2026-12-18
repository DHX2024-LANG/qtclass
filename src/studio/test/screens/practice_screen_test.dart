import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtclass_studio/models/practice_task.dart';
import 'package:qtclass_studio/screens/practice_screen.dart';
import 'package:qtclass_studio/services/task_api.dart';

import '../helpers/provider_fakes.dart';

Widget _wrap(TaskApi api) => MaterialApp(home: PracticeScreen(taskApi: api));

void main() {
  testWidgets('实践项目清单来自 provider /tasks，不显示本地交付读数', (tester) async {
    final api = FakeTaskApi(
      tasks: const [
        PracticeTask(
          id: 'sample-task-1',
          title: '示例任务一',
          description: '示例任务一摘要',
        ),
        PracticeTask(id: 'sample-task-2', title: '示例任务二'),
      ],
    );
    await tester.pumpWidget(_wrap(api));
    await tester.pumpAndSettle();

    expect(find.text('实践项目'), findsOneWidget);
    expect(find.text('示例任务一'), findsOneWidget);
    expect(find.text('sample-task-1'), findsOneWidget);
    expect(find.text('示例任务二'), findsOneWidget);
    expect(find.textContaining('只读投影'), findsOneWidget);
    expect(find.text('任务交付'), findsNothing);
    expect(find.textContaining('件'), findsNothing);
    expect(find.text('众包'), findsNothing);
  });

  testWidgets('无数据时诚实提示', (tester) async {
    await tester.pumpWidget(_wrap(FakeTaskApi()));
    await tester.pumpAndSettle();
    expect(find.text('还没有实践项目'), findsOneWidget);
  });

  testWidgets('任务加载失败给错误，重试后成功', (tester) async {
    final api = _FlakyTaskApi();
    await tester.pumpWidget(_wrap(api));
    await tester.pumpAndSettle();

    expect(find.textContaining('HTTP 503'), findsOneWidget);
    await tester.tap(find.text('重新加载'));
    await tester.pumpAndSettle();
    expect(find.text('示例任务一'), findsOneWidget);
    expect(api.calls, 2);
  });
}

class _FlakyTaskApi extends TaskApi {
  int calls = 0;

  @override
  Future<List<PracticeTask>> fetch() async {
    calls++;
    if (calls == 1) {
      throw const TaskApiException('任务清单加载失败（HTTP 503）', 503);
    }
    return const [PracticeTask(id: 'sample-task-1', title: '示例任务一')];
  }
}
