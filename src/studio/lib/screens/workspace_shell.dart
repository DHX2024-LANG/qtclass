import 'package:flutter/material.dart';

import '../widgets/common/account_entry.dart';
import 'cohort_screen.dart';
import 'course_list_screen.dart';
import 'home_screen.dart';
import 'practice_screen.dart';

/// 工作台外壳 — 侧边导航按业务对象排布：首页 / 课程 / 班级 / 实践项目。
/// 侧栏底部常驻管理员登录入口。
class WorkspaceShell extends StatefulWidget {
  const WorkspaceShell({
    super.key,
    this.homeScreen,
    this.courseListScreen,
    this.cohortScreen,
    this.practiceScreen,
  });

  /// 测试注入用；缺省走真实页面。
  final Widget? homeScreen;
  final Widget? courseListScreen;
  final Widget? cohortScreen;
  final Widget? practiceScreen;

  @override
  State<WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends State<WorkspaceShell> {
  int _index = 0;

  static const _labels = ['首页', '课程', '班级', '实践项目'];
  static const _icons = [
    Icons.home_outlined,
    Icons.menu_book_outlined,
    Icons.groups_outlined,
    Icons.assignment_outlined,
  ];

  void _go(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pages = [
      widget.homeScreen ??
          HomeScreen(
            onOpenCourses: () => _go(1),
            onOpenCohorts: () => _go(2),
            onOpenProjects: () => _go(3),
          ),
      widget.courseListScreen ?? const CourseListScreen(),
      widget.cohortScreen ?? const CohortScreen(),
      widget.practiceScreen ?? const PracticeScreen(),
    ];

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 168,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                  child: Text(
                    '工作台',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (var i = 0; i < _labels.length; i++)
                  ListTile(
                    dense: true,
                    leading: Icon(_icons[i], size: 20),
                    title: Text(_labels[i]),
                    selected: _index == i,
                    onTap: () => _go(i),
                  ),
                const Spacer(),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AccountEntry(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: IndexedStack(index: _index, children: pages),
          ),
        ],
      ),
    );
  }
}
