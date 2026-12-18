import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qtclass_studio/models/cohort_state.dart';
import 'package:qtclass_studio/models/enrollment.dart';
import 'package:qtclass_studio/screens/learn_screen.dart';
import 'package:qtclass_studio/screens/login_screen.dart';
import 'package:qtclass_studio/services/cohort_api.dart';
import 'package:qtclass_studio/services/enrollment_api.dart';
import 'package:qtclass_studio/services/management_store.dart';

import '../course_fixture.dart';
import '../helpers/provider_fakes.dart';

List<CohortState> _cohorts() => const [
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
    id: 'ai-creative-1',
    course: 'knowledge-work',
    name: '首期',
    phase: CohortPhase.recruiting,
    start: '11 月 25 日',
  ),
  CohortState(
    id: 'ai-office-1',
    course: 'big-data-intro',
    name: '首期',
    phase: CohortPhase.recruiting,
    start: '11 月 27 日',
  ),
];

Widget _wrap({CohortApi? cohortApi, EnrollmentApi? enrollmentApi}) =>
    ChangeNotifierProvider(
      create: (_) => ManagementStore.seed(),
      child: MaterialApp(
        home: LearnScreen(
          cohortApi: cohortApi ?? FakeCohortApi(cohorts: _cohorts()),
          enrollmentApi:
              enrollmentApi ?? FakeEnrollmentApi(board: EnrollmentBoard.empty),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadCourseFixture();
  });

  testWidgets('四页签按旅程词：班级 / 名册 / 学习进度 / 评审', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    expect(find.text('学习'), findsOneWidget);
    for (final tab in ['班级', '名册', '学习进度', '评审']) {
      expect(find.text(tab), findsOneWidget);
    }
    // 默认落在班级页签；课程键经 CourseService 映射成显示名
    expect(find.text('AI编程 · 首期'), findsOneWidget);
  });

  testWidgets('名册渲染种子学员', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.text('名册'));
    await tester.pumpAndSettle();
    expect(find.text('同学 A'), findsOneWidget);
    expect(find.text('AI编程 · 以作者身份产出'), findsOneWidget);
    expect(find.text('在读'), findsWidgets);
  });

  testWidgets('学习进度：课堂读数 + 录入记录闭环', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.text('学习进度'));
    await tester.pumpAndSettle();
    // 课堂账读数（原两本中的课堂一本）
    expect(find.text('学习记录提交'), findsOneWidget);
    expect(find.textContaining('同学 A · 1 篇'), findsOneWidget);
    expect(find.text('第 1 周学习记录'), findsOneWidget);

    await tester.tap(find.text('录入记录'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '第 2 周学习记录');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('第 2 周学习记录'), findsOneWidget);
    expect(find.textContaining('同学 A · 2 篇'), findsOneWidget);
  });

  testWidgets('班级：招生中 → 进行中 经 provider 写回，只进不退', (tester) async {
    // 班级页顶部多了报名卡，测试窗口调高，三张班级卡才都在首屏
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final cohortApi = FakeCohortApi(cohorts: _cohorts());
    await tester.pumpWidget(_wrap(cohortApi: cohortApi));
    await tester.pumpAndSettle();
    expect(find.text('招生中'), findsNWidgets(3));

    await tester.tap(find.text('下一步：进行中').first);
    await tester.pumpAndSettle();

    expect(cohortApi.written, hasLength(1));
    expect(cohortApi.written.single.phase, CohortPhase.running);
    expect(find.text('已迁移到「进行中」'), findsOneWidget);
    expect(find.text('进行中'), findsOneWidget, reason: '只剩 AI编程 一班是进行中');
    expect(find.text('下一步：进行中'), findsNWidgets(2));
  });

  testWidgets('编辑字段经 provider 写回', (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final cohortApi = FakeCohortApi(cohorts: _cohorts());
    await tester.pumpWidget(_wrap(cohortApi: cohortApi));
    await tester.pumpAndSettle();

    await tester.tap(find.text('编辑字段').first);
    await tester.pumpAndSettle();
    // 四栏顺序：开班 / 限额 / 报名窗口 / 报名条件
    await tester.enterText(find.byType(TextField).at(1), '免费 2 名');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(cohortApi.written, hasLength(1));
    expect(cohortApi.written.single.quota, '免费 2 名');
    expect(find.text('已保存班级字段'), findsOneWidget);
    expect(find.text('免费 2 名'), findsOneWidget);
  });

  testWidgets('写回失败提示错误，不假装已保存', (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final cohortApi = FakeCohortApi(
      cohorts: _cohorts(),
      writeError: const CohortApiException('当前账号不是管理员，不能修改班级', 403),
    );
    await tester.pumpWidget(_wrap(cohortApi: cohortApi));
    await tester.pumpAndSettle();

    await tester.tap(find.text('下一步：进行中').first);
    await tester.pumpAndSettle();

    expect(find.text('当前账号不是管理员，不能修改班级'), findsOneWidget);
    expect(find.text('招生中'), findsNWidgets(3), reason: '失败不改本地状态');
  });

  testWidgets('未登录写回：拉起登录页而不是只弹一句提示', (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final cohortApi = FakeCohortApi(
      cohorts: _cohorts(),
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

  testWidgets('评审：下结论入列', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.text('评审'));
    await tester.pumpAndSettle();
    expect(find.text('还没有评审结论'), findsOneWidget);

    await tester.tap(find.text('下结论'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('一周考核'), findsOneWidget);
    expect(find.text('留作免费学员'), findsOneWidget);
  });
}
