import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/practice_task.dart';
import '../services/management_store.dart';
import '../services/task_api.dart';

/// 众包 — 实践项目和任务：项目清单来自 provider `GET /tasks`（对齐 lite 任务书），
/// 交付读数仍取本地管理数据（学习云成果未接入前的管理原料）。
class CrowdScreen extends StatefulWidget {
  const CrowdScreen({super.key, this.taskApi});

  /// 任务清单数据源；测试注入，缺省走网关。
  final TaskApi? taskApi;

  @override
  State<CrowdScreen> createState() => _CrowdScreenState();
}

class _CrowdScreenState extends State<CrowdScreen> {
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
    final store = context.watch<ManagementStore>();
    final theme = Theme.of(context);
    final byTask = store.deliveriesByTask();
    final tasks = _tasks;

    return Scaffold(
      appBar: AppBar(title: const Text('众包')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('只读投影 · 自己与 B端/G端同一页', style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Text('实践项目', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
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
                trailing: Text('${byTask[t.id] ?? 0} 件'),
              ),
          const Divider(),
          Text('任务交付', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          if (store.learners.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('没有学员'),
            )
          else
            for (final l in store.learners)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.title),
                subtitle: Text(l.cohort),
                trailing: Text('${store.deliveryCountOf(l.id)} 件'),
              ),
        ],
      ),
    );
  }
}
