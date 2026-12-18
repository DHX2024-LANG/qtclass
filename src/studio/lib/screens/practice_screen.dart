import 'package:flutter/material.dart';

import '../models/practice_task.dart';
import '../services/task_api.dart';
import '../theme/studio_theme.dart';
import '../widgets/common/state_views.dart';
import '../widgets/common/studio_page.dart';
import 'practice_detail_screen.dart';

/// 工作台 · 实践 — 教学实践任务清单（provider `GET /tasks`）。
///
/// 分组按任务 id 前缀自动归类：`trial-` 测评项目，`feedback-` / `contribution-` /
/// `proposal-` 社区贡献，其余为其他；空分组不展示。
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, this.taskApi});

  /// 任务清单数据源；测试注入，缺省走网关。
  final TaskApi? taskApi;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  static const _groupOrder = ['测评项目', '社区贡献', '其他'];

  late final TaskApi _api = widget.taskApi ?? TaskApi();
  List<PracticeTask>? _tasks;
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
      final tasks = await _api.fetch();
      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _loading = false;
      });
    } on TaskApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '实践加载失败，请稍后重试';
        _loading = false;
      });
    }
  }

  static String groupOf(String id) {
    if (id.startsWith('trial-')) return '测评项目';
    if (id.startsWith('feedback-') ||
        id.startsWith('contribution-') ||
        id.startsWith('proposal-')) {
      return '社区贡献';
    }
    return '其他';
  }

  @override
  Widget build(BuildContext context) {
    return StudioPage(
      title: '实践',
      description: '查看教学实践',
      children: _buildBody(context),
    );
  }

  List<Widget> _buildBody(BuildContext context) {
    if (_loading) return const [LoadingView('实践加载中…')];
    if (_error != null) {
      return [ErrorView(message: _error!, onRetry: _load)];
    }
    final tasks = _tasks ?? const <PracticeTask>[];
    if (tasks.isEmpty) return const [EmptyView('还没有实践')];

    final groups = <String, List<PracticeTask>>{};
    for (final task in tasks) {
      groups.putIfAbsent(groupOf(task.id), () => []).add(task);
    }

    return [
      for (final name in _groupOrder)
        if ((groups[name] ?? const []).isNotEmpty) ...[
          SectionTitle(name),
          _TaskGroupCard(
            tasks: groups[name]!,
            onOpen: (task) => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PracticeDetailScreen(task: task),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
    ];
  }
}

class _TaskGroupCard extends StatelessWidget {
  const _TaskGroupCard({required this.tasks, required this.onOpen});

  final List<PracticeTask> tasks;
  final ValueChanged<PracticeTask> onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: StudioColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: StudioColors.divider),
      ),
      child: Column(
        children: [
          for (var i = 0; i < tasks.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _TaskRow(task: tasks[i], onTap: () => onOpen(tasks[i])),
          ],
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.onTap});

  final PracticeTask task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: StudioColors.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    task.id,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StudioColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              '打开 ->',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StudioColors.brand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
