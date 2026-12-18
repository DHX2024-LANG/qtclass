import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtclass_studio/models/cohort_state.dart';
import 'package:qtclass_studio/models/enrollment.dart';
import 'package:qtclass_studio/screens/cohort_screen.dart';
import 'package:qtclass_studio/screens/login_screen.dart';
import 'package:qtclass_studio/services/cohort_api.dart';
import 'package:qtclass_studio/services/enrollment_api.dart';

import '../course_fixture.dart';
import '../helpers/provider_fakes.dart';

const _cohorts = [
  CohortState(
    id: 'ai-programming-1',
    course: 'vibe-coding',
    name: '首期',
    phase: CohortPhase.recruiting,
    quota: '免费 3~5 名',
    window: '免费班 11 月 23 日起开放',
    apply: '按第 1 课交成品：自己上线的游戏网址，附一段制作说明',
  ),
  CohortState(
    id: 'ai-office-1',
    course: 'knowledge-work',
    name: '首期',
    phase: CohortPhase.recruiting,
    start: '11 月 25 日',
  ),
  CohortState(
    id: 'ai-creative-1',
    course: 'big-data-intro',
    name: '首期',
    phase: CohortPhase.recruiting,
    start: '11 月 27 日',
  ),
];

Widget _wrap({CohortApi? cohortApi, EnrollmentApi? enrollmentApi}) =>
    MaterialApp(
      home: CohortScreen(
        cohortApi: cohortApi ?? FakeCohortApi(cohorts: _cohorts),
        enrollmentApi:
            enrollmentApi ?? FakeEnrollmentApi(board: EnrollmentBoard.empty),
      ),
    );

final _board = EnrollmentBoard(
  rows: [
    Enrollment(
      subject: 'sub-1',
      username: 'alice',
      cohortId: 'ai-programming-1',
      createdAt: DateTime(2026, 12, 8, 10, 30),
    ),
    Enrollment(
      subject: 'sub-2',
      username: 'bob',
      cohortId: 'ai-programming-1',
      createdAt: DateTime(2026, 12, 8, 11, 5),
    ),
    Enrollment(
      subject: 'sub-3',
      username: 'carol',
      cohortId: 'ai-office-1',
      createdAt: DateTime(2026, 12, 8, 12),
    ),
  ],
  counts: {'ai-programming-1': 2, 'ai-office-1': 1},
);

void _setLargeScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1280, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadCourseFixture();
  });

  testWidgets('班级页展示班级与报名聚合（数据来自 provider）', (tester) async {
    _setLargeScreen(tester);
    await tester.pumpWidget(
      _wrap(enrollmentApi: FakeEnrollmentApi(board: _board)),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, '班级'), findsOneWidget);
    expect(find.text('AI编程 · 首期'), findsOneWidget);
    expect(find.textContaining('学员端提交，本页只读'), findsOneWidget);
    expect(find.text('报名 2 人'), findsOneWidget);
    expect(find.text('报名 1 人'), findsOneWidget);
    // 没有报名的班也给 0，不是空白——后台要能分清「零」和「没数据」
    expect(find.text('报名 0 人'), findsOneWidget);
  });

  testWidgets('查看名单列出报名人与时间', (tester) async {
    _setLargeScreen(tester);
    await tester.pumpWidget(
      _wrap(enrollmentApi: FakeEnrollmentApi(board: _board)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('看名单').first);
    await tester.pumpAndSettle();

    expect(find.text('报名名单 · AI编程 · 首期'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('bob'), findsOneWidget);
    expect(find.textContaining('2026-12-08 10:30'), findsOneWidget);
  });

  testWidgets('非管理员：提示不是管理员并给管理员登录入口', (tester) async {
    _setLargeScreen(tester);
    await tester.pumpWidget(
      _wrap(
        enrollmentApi: FakeEnrollmentApi(
          error: const EnrollmentApiException('当前账号不是管理员，看不到报名数据', 403),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('当前账号不是管理员，看不到报名数据'), findsOneWidget);
    expect(find.text('管理员登录'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('报名加载失败可重试：重试后拿到数据', (tester) async {
    _setLargeScreen(tester);
    final api = _FlakyEnrollmentApi();
    await tester.pumpWidget(_wrap(enrollmentApi: api));
    await tester.pumpAndSettle();

    expect(find.textContaining('加载失败'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('报名 2 人'), findsOneWidget);
    expect(api.calls, 2);
  });

  testWidgets('一个人都没报名时说「还没有人报名」', (tester) async {
    _setLargeScreen(tester);
    await tester.pumpWidget(
      _wrap(enrollmentApi: FakeEnrollmentApi(board: EnrollmentBoard.empty)),
    );
    await tester.pumpAndSettle();

    expect(find.text('还没有人报名'), findsOneWidget);
    expect(find.textContaining('学员端提交，本页只读'), findsNothing);
  });

  testWidgets('班级：招生中 → 进行中 经 provider 写回，只进不退', (tester) async {
    _setLargeScreen(tester);
    final cohortApi = FakeCohortApi(cohorts: _cohorts);
    await tester.pumpWidget(_wrap(cohortApi: cohortApi));
    await tester.pumpAndSettle();
    expect(find.text('招生中'), findsNWidgets(3));

    await tester.tap(find.text('下一步：进行中').first);
    await tester.pumpAndSettle();

    expect(cohortApi.written, hasLength(1));
    expect(cohortApi.written.single.phase, CohortPhase.running);
    expect(find.text('已迁移到「进行中」'), findsOneWidget);
    expect(find.text('进行中'), findsOneWidget);
    expect(find.text('下一步：进行中'), findsNWidgets(2));
  });

  testWidgets('编辑字段经 provider 写回', (tester) async {
    _setLargeScreen(tester);
    final cohortApi = FakeCohortApi(cohorts: _cohorts);
    await tester.pumpWidget(_wrap(cohortApi: cohortApi));
    await tester.pumpAndSettle();

    await tester.tap(find.text('编辑字段').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '免费 2 名');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(cohortApi.written, hasLength(1));
    expect(cohortApi.written.single.quota, '免费 2 名');
    expect(find.text('已保存班级字段'), findsOneWidget);
    expect(find.text('免费 2 名'), findsOneWidget);
  });

  testWidgets('写回失败提示错误，不假装已保存', (tester) async {
    _setLargeScreen(tester);
    final cohortApi = FakeCohortApi(
      cohorts: _cohorts,
      writeError: const CohortApiException('当前账号不是管理员，不能修改班级', 403),
    );
    await tester.pumpWidget(_wrap(cohortApi: cohortApi));
    await tester.pumpAndSettle();

    await tester.tap(find.text('下一步：进行中').first);
    await tester.pumpAndSettle();

    expect(find.text('当前账号不是管理员，不能修改班级'), findsOneWidget);
    expect(find.text('招生中'), findsNWidgets(3));
  });

  testWidgets('未登录写回：拉起登录页而不是只弹一句提示', (tester) async {
    _setLargeScreen(tester);
    final cohortApi = FakeCohortApi(
      cohorts: _cohorts,
      writeError: const CohortApiException('未登录：修改班级需要管理员账号', 401),
    );
    await tester.pumpWidget(_wrap(cohortApi: cohortApi));
    await tester.pumpAndSettle();

    await tester.tap(find.text('下一步：进行中').first);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('班级加载失败给错误与重试，不拿本地种子冒充', (tester) async {
    final cohortApi = FakeCohortApi(
      fetchError: const CohortApiException('班级加载失败（HTTP 503）', 503),
    );
    await tester.pumpWidget(_wrap(cohortApi: cohortApi));
    await tester.pumpAndSettle();

    expect(find.textContaining('HTTP 503'), findsOneWidget);
    expect(find.text('重新加载'), findsOneWidget);
    expect(find.text('AI编程 · 首期'), findsNothing);
  });
}

/// 第一次失败、之后成功的桩，用来验重试真的重新请求。
class _FlakyEnrollmentApi extends EnrollmentApi {
  int calls = 0;

  @override
  Future<EnrollmentBoard> fetch({String? cohortId}) async {
    calls++;
    if (calls == 1) {
      throw const EnrollmentApiException('报名数据加载失败（HTTP 502）', 502);
    }
    return _board;
  }
}
