import 'package:flutter/material.dart';

import '../models/course.dart';
import '../services/course_service.dart';
import '../theme/studio_theme.dart';
import '../widgets/common/state_views.dart';
import '../widgets/common/studio_page.dart';
import '../widgets/course/course_card.dart';
import 'course_detail_screen.dart';

/// 工作台 · 课程 — 课程资产目录，只读。
///
/// 搜索按课程名称本地过滤，难度按 badgeClass 本地过滤；provider 无搜索接口。
class CourseListScreen extends StatefulWidget {
  const CourseListScreen({super.key, this.loader});

  /// 目录加载函数；测试注入，缺省走 provider `GET /courses`。
  final Future<void> Function()? loader;

  @override
  State<CourseListScreen> createState() => _CourseListScreenState();
}

class _CourseListScreenState extends State<CourseListScreen> {
  static const _difficultyLabels = <String, String>{
    'beginner': '入门',
    'intermediate': '进阶',
    'advanced': '高阶',
    'capstone': '实训',
  };

  late final Future<void> Function() _loader =
      widget.loader ?? CourseService.load;
  final TextEditingController _search = TextEditingController();

  bool _loading = true;
  String? _error;
  List<Course> _courses = const [];
  String _query = '';
  String _difficulty = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _loader();
      if (!mounted) return;
      setState(() {
        _courses = CourseService.all;
        _loading = false;
      });
    } on CourseServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '课程加载失败，请稍后重试';
        _loading = false;
      });
    }
  }

  List<Course> get _filtered {
    final q = _query.trim().toLowerCase();
    return [
      for (final c in _courses)
        if ((q.isEmpty || c.name.toLowerCase().contains(q)) &&
            (_difficulty == 'all' || c.badgeClass == _difficulty))
          c,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return StudioPage(
      title: '课程',
      description: '管理和查看教学课程',
      toolbar: _loading || _error != null ? null : _buildToolbar(context),
      children: _buildBody(context),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final searchField = TextField(
      controller: _search,
      onChanged: (value) => setState(() => _query = value),
      decoration: const InputDecoration(
        hintText: '搜索课程',
        prefixIcon: Icon(Icons.search, size: 18),
      ),
    );
    final filter = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: StudioColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: StudioColors.divider),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _difficulty,
          isDense: true,
          style: const TextStyle(fontSize: 13, color: StudioColors.text),
          items: [
            const DropdownMenuItem(value: 'all', child: Text('全部难度')),
            for (final entry in _difficultyLabels.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _difficulty = value);
          },
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [searchField, const SizedBox(height: 10), filter],
          );
        }
        return Row(
          children: [
            Expanded(child: searchField),
            const SizedBox(width: 12),
            filter,
          ],
        );
      },
    );
  }

  List<Widget> _buildBody(BuildContext context) {
    if (_loading) return const [LoadingView('课程加载中…')];
    if (_error != null) {
      return [ErrorView(message: _error!, onRetry: _load)];
    }
    if (_courses.isEmpty) return const [EmptyView('还没有课程')];
    final courses = _filtered;
    if (courses.isEmpty) return const [EmptyView('没有匹配的课程')];

    return [
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 720 ? 2 : 1;
          const gap = 16.0;
          final cardWidth =
              (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final course in courses)
                SizedBox(
                  width: cardWidth,
                  child: CourseCard(
                    course: course,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CourseDetailScreen(courseId: course.id),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ];
  }
}
