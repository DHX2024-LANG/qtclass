import 'package:flutter/material.dart';

import '../models/cohort_state.dart';
import '../services/cohort_api.dart';
import '../services/course_service.dart';
import '../services/enrollment_api.dart';

/// 工作台首页 — 只放有接口依据的信息：
/// 待处理（班级报名聚合与状态机下一步）与快捷入口。
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.cohortApi,
    this.enrollmentApi,
    this.onOpenCourses,
    this.onOpenCohorts,
    this.onOpenProjects,
  });

  final CohortApi? cohortApi;
  final EnrollmentApi? enrollmentApi;
  final VoidCallback? onOpenCourses;
  final VoidCallback? onOpenCohorts;
  final VoidCallback? onOpenProjects;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final CohortApi _cohortApi = widget.cohortApi ?? CohortApi();
  late final EnrollmentApi _enrollmentApi =
      widget.enrollmentApi ?? EnrollmentApi();

  List<CohortState>? _cohorts;
  Map<String, int> _counts = const {};
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cohorts = await _cohortApi.fetch();
      var counts = const <String, int>{};
      try {
        final board = await _enrollmentApi.fetch();
        counts = board.counts;
      } on EnrollmentApiException catch (e) {
        // 未登录或非管理员时拿不到报名数，待处理的下一步仍可展示。
        if (!e.needsLogin && !e.needsAdmin) rethrow;
      }
      if (!mounted) return;
      setState(() {
        _cohorts = cohorts;
        _counts = counts;
        _loading = false;
      });
    } on CohortApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '待处理加载失败，请稍后重试';
        _loading = false;
      });
    }
  }

  bool _isPending(CohortState c) =>
      (_counts[c.id] ?? 0) > 0 || c.nextPhase != null;

  String _courseLabel(CohortState c) =>
      CourseService.byId(c.course)?.name ?? c.course;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('首页')),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return const Center(child: Text('待处理加载中…'));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('重新加载')),
          ],
        ),
      );
    }
    final pending = [
      for (final c in _cohorts ?? const <CohortState>[])
        if (_isPending(c)) c,
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('待处理', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (pending.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('没有待处理事项'),
          )
        else
          for (final c in pending)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_courseLabel(c)} · ${c.name}',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(_detailOf(c), style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: widget.onOpenCohorts,
                      child: const Text('查看'),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 24),
        Text('快捷入口', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.tonal(
              onPressed: widget.onOpenCourses,
              child: const Text('课程'),
            ),
            FilledButton.tonal(
              onPressed: widget.onOpenCohorts,
              child: const Text('班级'),
            ),
            FilledButton.tonal(
              onPressed: widget.onOpenProjects,
              child: const Text('实践项目'),
            ),
          ],
        ),
      ],
    );
  }

  String _detailOf(CohortState c) {
    final parts = <String>[
      if ((_counts[c.id] ?? 0) > 0) '报名 ${_counts[c.id]} 人',
      if (c.nextPhase != null) '下一步：${c.nextPhase!.label}',
    ];
    return parts.join(' · ');
  }
}
