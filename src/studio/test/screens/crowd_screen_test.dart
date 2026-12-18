import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qtclass_studio/models/practice_task.dart';
import 'package:qtclass_studio/screens/crowd_screen.dart';
import 'package:qtclass_studio/services/management_store.dart';
import 'package:qtclass_studio/services/task_api.dart';

import '../helpers/provider_fakes.dart';

Widget _wrap(ManagementStore store, TaskApi api) =>
    ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(home: CrowdScreen(taskApi: api)),
    );

void main() {
  testWidgets('实践项目清单来自 provider /tasks，交付读数照常显示', (tester) async {
    final store = ManagementStore.seed();
    store.addDelivery(
      const Delivery(
        learnerId: 'aaaa1111-2222-4333-8444-555566667777',
        taskId: 'sample-task-1',
      ),
    );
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
    await tester.pumpWidget(_wrap(store, api));
    await tester.pumpAndSettle();

    expect(find.text('众包'), findsOneWidget);
    expect(find.text('示例任务一'), findsOneWidget);
    expect(find.text('sample-task-1'), findsOneWidget);
    expect(find.text('示例任务二'), findsOneWidget);
    expect(find.text('1 件'), findsWidgets);
    expect(find.textContaining('只读投影'), findsOneWidget);
    // 旧的本地任务种子不再出现
    expect(find.text('第二大脑创建插件'), findsNothing);

    await tester.scrollUntilVisible(find.text('同学 A'), 300);
    expect(find.text('任务交付'), findsOneWidget);
  });

  testWidgets('无数据时诚实提示', (tester) async {
    await tester.pumpWidget(_wrap(ManagementStore(), FakeTaskApi()));
    await tester.pumpAndSettle();
    expect(find.text('还没有实践项目'), findsOneWidget);
    expect(find.text('没有学员'), findsOneWidget);
  });

  testWidgets('任务加载失败给错误，重试后成功', (tester) async {
    final api = _FlakyTaskApi();
    await tester.pumpWidget(_wrap(ManagementStore(), api));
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
