import 'package:flutter/material.dart';

import '../models/practice_task.dart';
import '../services/task_api.dart';

/// 工作台 · 实践项目 — 任务定义只读清单（provider `GET /tasks`）。
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, this.taskApi});

  /// 任务清单数据源；测试注入，缺省走网关。
  final TaskApi? taskApi;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  late final TaskApi _api = widget.taskApi ?? TaskApi();
  List<PracticeTask>? _tasks;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final tasks = await _api.fetch();
      if (!mounted) return;
      setState(() => _tasks = tasks);
    } on TaskApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = '实践项目加载失败，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tasks = _tasks;
    return Scaffold(
      appBar: AppBar(title: const Text('实践项目')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('只读投影 · 自己与 B端/G端同一页', style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          if (_error != null) ...[
            Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: _load, child: const Text('重新加载')),
            ),
          ] else if (tasks == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('实践项目加载中…'),
            )
          else if (tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('还没有实践项目'),
            )
          else
            for (final t in tasks)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t.title),
                subtitle: Text(t.id),
              ),
        ],
      ),
    );
  }
}
