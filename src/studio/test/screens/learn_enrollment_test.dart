import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qtclass_studio/models/cohort_state.dart';
import 'package:qtclass_studio/models/enrollment.dart';
import 'package:qtclass_studio/screens/learn_screen.dart';
import 'package:qtclass_studio/services/enrollment_api.dart';
import 'package:qtclass_studio/services/management_store.dart';

import '../course_fixture.dart';
import '../helpers/provider_fakes.dart';
import '../helpers/seed.dart';

List<CohortState> _cohorts() => const [
  CohortState(
    id: 'ai-programming-1',
    course: 'vibe-coding',
    name: '首期',
    phase: CohortPhase.recruiting,
  ),
  CohortState(
    id: 'ai-office-1',
    course: 'knowledge-work',
    name: '首期',
    phase: CohortPhase.recruiting,
  ),
  CohortState(
    id: 'ai-creative-1',
    course: 'big-data-intro',
    name: '首期',
    phase: CohortPhase.recruiting,
  ),
];

Widget _app(EnrollmentApi api) => MaterialApp(
  home: ChangeNotifierProvider(
    create: (_) => ManagementStore.seed(),
    child: LearnScreen(
      enrollmentApi: api,
      cohortApi: FakeCohortApi(cohorts: _cohorts()),
    ),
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

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUpAll(() async {
    await loadCourseFixture();
  });

  testWidgets('班级页显示各班报名人数（数据来自 provider）', (tester) async {
    // 三张班级卡都要建出来，窗口调高到一屏放得下
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(FakeEnrollmentApi(board: _board)));
    await tester.pumpAndSettle();

    expect(find.textContaining('学员端提交，本页只读'), findsOneWidget);
    expect(find.text('报名 2 人'), findsOneWidget);
    expect(find.text('报名 1 人'), findsOneWidget);
    // 没有报名的班也给 0，不是空白——后台要能分清「零」和「没数据」
    expect(find.text('报名 0 人'), findsOneWidget);
  });

  testWidgets('查看名单列出报名人与时间', (tester) async {
    setLargeScreen(tester);
    await tester.pumpWidget(_app(FakeEnrollmentApi(board: _board)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('看名单').first);
    await tester.pumpAndSettle();

    expect(find.text('报名名单 · AI编程 · 首期'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('bob'), findsOneWidget);
    expect(find.textContaining('2026-12-08 10:30'), findsOneWidget);
  });

  testWidgets('非管理员：提示不是管理员并给管理员登录入口', (tester) async {
    setLargeScreen(tester);
    await tester.pumpWidget(
      _app(
        FakeEnrollmentApi(
          error: const EnrollmentApiException('当前账号不是管理员，看不到报名数据', 403),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('当前账号不是管理员，看不到报名数据'), findsOneWidget);
    expect(find.text('管理员登录'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });

  testWidgets('加载失败可重试：重试后拿到数据', (tester) async {
    setLargeScreen(tester);
    final api = FlakyEnrollmentApi();
    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();

    expect(find.textContaining('加载失败'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('报名 2 人'), findsOneWidget);
    expect(api.calls, 2);
  });

  testWidgets('一个人都没报名时说「还没有人报名」，不发散成空表', (tester) async {
    setLargeScreen(tester);
    await tester.pumpWidget(
      _app(FakeEnrollmentApi(board: EnrollmentBoard.empty)),
    );
    await tester.pumpAndSettle();

    expect(find.text('还没有人报名'), findsOneWidget);
    expect(find.textContaining('学员端提交，本页只读'), findsNothing);
  });
}

/// 第一次失败、之后成功的桩，用来验重试真的重新请求。
class FlakyEnrollmentApi extends EnrollmentApi {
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
