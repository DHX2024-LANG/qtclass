import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtclass_studio/models/practice_task.dart';
import 'package:qtclass_studio/screens/practice_detail_screen.dart';
import 'package:qtclass_studio/screens/practice_screen.dart';
import 'package:qtclass_studio/services/task_api.dart';

import '../helpers/provider_fakes.dart';

Widget _wrap(TaskApi api) => MaterialApp(home: PracticeScreen(taskApi: api));

const _tasks = [
  PracticeTask(id: 'trial-qtdata-lite', title: '测评量潮数据 Lite'),
  PracticeTask(id: 'trial-qtclass-lite', title: '测评量潮课堂 Lite'),
  PracticeTask(id: 'feedback-qtclass-site', title: '收集课堂 Site 的外部反馈'),
  PracticeTask(id: 'contribution-qtclass-site', title: '给量潮课堂 Site 提一个 PR'),
  PracticeTask(id: 'proposal-qtclass-site', title: '给量潮课堂 Site 提一个 Issue'),
  PracticeTask(id: 'sample-task-1', title: '示例任务一'),
];

void main() {
  testWidgets('实践清单来自 provider /tasks，按任务 id 前缀分组', (tester) async {
    await tester.pumpWidget(_wrap(FakeTaskApi(tasks: _tasks)));
    await tester.pumpAndSettle();

    expect(find.text('实践'), findsOneWidget);
    expect(find.text('查看教学实践'), findsOneWidget);
    expect(find.text('测评项目'), findsOneWidget);
    expect(find.text('社区贡献'), findsOneWidget);
    expect(find.text('其他'), findsOneWidget);

    expect(find.text('测评量潮数据 Lite'), findsOneWidget);
    expect(find.text('trial-qtdata-lite'), findsOneWidget);
    expect(find.text('给量潮课堂 Site 提一个 PR'), findsOneWidget);
    expect(find.text('示例任务一'), findsOneWidget);
    expect(find.text('打开 ->'), findsNWidgets(6));
    expect(find.text('任务交付'), findsNothing);
    expect(find.text('众包'), findsNothing);
  });

  testWidgets('空分组不展示', (tester) async {
    await tester.pumpWidget(
      _wrap(
        FakeTaskApi(
          tasks: const [
            PracticeTask(id: 'trial-1', title: '测评一'),
            PracticeTask(id: 'proposal-1', title: '提议一'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('测评项目'), findsOneWidget);
    expect(find.text('社区贡献'), findsOneWidget);
    expect(find.text('其他'), findsNothing);
  });

  testWidgets('点击任务进入只读实践详情', (tester) async {
    await tester.pumpWidget(
      _wrap(
        FakeTaskApi(
          tasks: const [
            PracticeTask(
              id: 'trial-qtdata-lite',
              title: '测评量潮数据 Lite',
              detail: PracticeTaskDetail(
                business: '量潮数据',
                status: '待认领',
                background: '任务背景',
                content: ['任务内容'],
                inputs: ['输入地址'],
                deliverable: ['交付说明'],
                acceptance: ['验收标准'],
                notes: ['备注说明'],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('测评量潮数据 Lite'));
    await tester.pumpAndSettle();

    expect(find.byType(PracticeDetailScreen), findsOneWidget);
    expect(find.text('实践 / trial-qtdata-lite'), findsOneWidget);
    expect(find.text('任务定义只读'), findsOneWidget);
    expect(find.text('待认领'), findsOneWidget);
    expect(find.text('业务：量潮数据'), findsOneWidget);
    expect(find.text('任务背景'), findsOneWidget);
    expect(find.text('任务内容'), findsOneWidget);
    expect(find.text('输入地址'), findsOneWidget);
    expect(find.text('交付说明'), findsOneWidget);
    expect(find.text('验收标准'), findsOneWidget);
    expect(find.text('备注说明'), findsOneWidget);
    expect(find.text('编辑'), findsNothing);
  });

  testWidgets('无数据时诚实提示', (tester) async {
    await tester.pumpWidget(_wrap(FakeTaskApi()));
    await tester.pumpAndSettle();
    expect(find.text('还没有实践'), findsOneWidget);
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
