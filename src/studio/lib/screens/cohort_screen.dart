import 'package:flutter/material.dart';

import '../models/cohort_state.dart';
import '../models/enrollment.dart';
import '../services/cohort_api.dart';
import '../services/course_service.dart';
import '../services/enrollment_api.dart';
import 'login_screen.dart';

/// 工作台 · 班级 — 班级生命周期与报名后台（管理员）。
///
/// 班级来自 provider `GET /cohorts`，写回经 `PUT /admin/cohorts/{id}`；
/// 报名数据来自 `GET /admin/enrollments`，本页只读展示。
/// 学员交互全部在 lite，本页不设学员入口。
class CohortScreen extends StatefulWidget {
  const CohortScreen({super.key, this.enrollmentApi, this.cohortApi});

  /// 报名数据源；测试注入，缺省走网关。
  final EnrollmentApi? enrollmentApi;

  /// 班级数据源；测试注入，缺省走网关。
  final CohortApi? cohortApi;

  @override
  State<CohortScreen> createState() => _CohortScreenState();
}

String _fmtTime(DateTime? time) {
  if (time == null) return '—';
  final d = time.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

class _CohortScreenState extends State<CohortScreen> {
  late final EnrollmentApi _api = widget.enrollmentApi ?? EnrollmentApi();
  late final CohortApi _cohortApi = widget.cohortApi ?? CohortApi();
  EnrollmentBoard? _board;
  List<CohortState>? _cohorts;
  String? _error;
  bool _needsAdmin = false;
  bool _needsLogin = false;
  bool _loading = false;
  String? _cohortsError;
  bool _cohortsLoading = false;

  @override
  void initState() {
    super.initState();
    _loadCohorts();
    _load();
  }

  Future<void> _loadCohorts() async {
    setState(() {
      _cohortsLoading = true;
      _cohortsError = null;
    });
    try {
      final rows = await _cohortApi.fetch();
      if (!mounted) return;
      setState(() {
        _cohorts = rows;
        _cohortsLoading = false;
      });
    } on CohortApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _cohortsError = e.message;
        _cohortsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cohortsError = '班级加载失败，请稍后重试';
        _cohortsLoading = false;
      });
    }
  }

  Future<void> _saveCohort(
    CohortState next, {
    required String successMessage,
    bool afterLogin = false,
  }) async {
    try {
      final saved = await _cohortApi.writeBack(next);
      if (!mounted) return;
      setState(() {
        final rows = _cohorts ?? const <CohortState>[];
        _cohorts = [for (final c in rows) c.id == saved.id ? saved : c];
      });
      _snack(successMessage);
    } on CohortApiException catch (e) {
      if (!mounted) return;
      if (e.needsLogin && !afterLogin) {
        final ok = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
        if (ok == true && mounted) {
          await _loadCohorts();
          await _load();
          if (mounted) {
            await _saveCohort(
              next,
              successMessage: successMessage,
              afterLogin: true,
            );
          }
        }
        return;
      }
      _snack(e.message);
    } catch (_) {
      if (!mounted) return;
      _snack('班级保存失败，请检查网络后重试');
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _transition(CohortState c, CohortPhase to) async {
    final next = c.transitionTo(to);
    if (next == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('迁移非法')));
      return;
    }
    await _saveCohort(next, successMessage: '已迁移到「${to.label}」');
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final board = await _api.fetch();
      if (!mounted) return;
      setState(() {
        _board = board;
        _needsAdmin = false;
        _needsLogin = false;
      });
    } on EnrollmentApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _needsAdmin = e.needsAdmin;
        _needsLogin = e.needsLogin;
        _board = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '报名数据加载失败，请稍后重试';
        _board = null;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _login() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (ok == true) await _load();
  }

  String _courseLabel(CohortState c) =>
      CourseService.byId(c.course)?.name ?? c.course;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('班级')),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final cohorts = _cohorts;
    if (cohorts == null) {
      if (_cohortsLoading) {
        return const Center(child: Text('班级加载中…'));
      }
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_cohortsError ?? '班级未加载'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _loadCohorts, child: const Text('重新加载')),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _enrollmentBar(context),
        if (cohorts.isEmpty)
          const Center(child: Text('没有班级'))
        else
          for (final c in cohorts)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_courseLabel(c)} · ${c.name}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (_board != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text(
                              '报名 ${_board!.counts[c.id] ?? 0} 人',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        Chip(label: Text(c.phase.label)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _fieldRow('开班', c.start),
                    _fieldRow('限额', c.quota),
                    _fieldRow('报名窗口', c.window),
                    _fieldRow('报名条件', c.apply),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (c.nextPhase != null)
                          FilledButton.tonal(
                            onPressed: () => _transition(c, c.nextPhase!),
                            child: Text('下一步：${c.nextPhase!.label}'),
                          ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => _editCohort(c),
                          child: const Text('编辑字段'),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _board == null
                              ? null
                              : () => _showRosterDialog(
                                  context,
                                  '${_courseLabel(c)} · ${c.name}',
                                  _board!.ofCohort(c.id),
                                ),
                          icon: const Icon(Icons.people_outline, size: 18),
                          label: const Text('看名单'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  /// 报名状态条：一行话说清数据来自哪、一共几个人；出错时给登录与重试。
  Widget _enrollmentBar(BuildContext context) {
    final theme = Theme.of(context);
    final board = _board;
    final total = board == null
        ? 0
        : board.counts.values.fold<int>(0, (sum, n) => sum + n);
    final cohorts = _cohorts ?? const <CohortState>[];
    final unknown = <String>[
      for (final id in (board?.counts.keys.toList() ?? <String>[])..sort())
        if (!cohorts.any((c) => c.id == id)) id,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _error ?? _barText(board, total),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _error == null ? null : theme.colorScheme.error,
                  ),
                ),
              ),
              IconButton(
                tooltip: '刷新报名',
                visualDensity: VisualDensity.compact,
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh, size: 18),
              ),
            ],
          ),
          if (_error != null)
            Wrap(
              spacing: 8,
              children: [
                TextButton(onPressed: _load, child: const Text('重试')),
                if (_needsLogin || _needsAdmin)
                  FilledButton.tonal(
                    onPressed: _login,
                    child: const Text('管理员登录'),
                  ),
              ],
            ),
          if (unknown.isNotEmpty)
            Text(
              '另有报名班级不在班级表：${unknown.join('、')}',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }

  String _barText(EnrollmentBoard? board, int total) {
    if (board == null) return _loading ? '报名数据加载中…' : '报名数据未加载';
    if (total == 0) return '还没有人报名';
    return '报名 $total 人 · 学员端提交，本页只读';
  }

  Future<void> _showRosterDialog(
    BuildContext context,
    String label,
    List<Enrollment> rows,
  ) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('报名名单 · $label'),
        content: SizedBox(
          width: 420,
          child: rows.isEmpty
              ? const Text('还没有人报名')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in rows)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          r.username.isEmpty ? r.subject : r.username,
                        ),
                        subtitle: Text(
                          '${r.subject} · ${_fmtTime(r.createdAt)}',
                        ),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Future<void> _editCohort(CohortState c) async {
    final start = c.start ?? '';
    final quota = c.quota ?? '';
    final window = c.window ?? '';
    final apply = c.apply ?? '';
    var newStart = start;
    var newQuota = quota;
    var newWindow = window;
    var newApply = apply;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('编辑字段 · ${_courseLabel(c)}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: TextEditingController(text: start),
                decoration: const InputDecoration(labelText: '开班日期（无则留空）'),
                onChanged: (v) => newStart = v,
              ),
              TextField(
                controller: TextEditingController(text: quota),
                decoration: const InputDecoration(labelText: '限额（无则留空）'),
                onChanged: (v) => newQuota = v,
              ),
              TextField(
                controller: TextEditingController(text: window),
                decoration: const InputDecoration(labelText: '报名窗口（无则留空）'),
                onChanged: (v) => newWindow = v,
              ),
              TextField(
                controller: TextEditingController(text: apply),
                decoration: const InputDecoration(labelText: '报名条件（无则留空）'),
                onChanged: (v) => newApply = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    await _saveCohort(
      CohortState(
        id: c.id,
        course: c.course,
        name: c.name,
        phase: c.phase,
        start: newStart.trim().isEmpty ? null : newStart.trim(),
        quota: newQuota.trim().isEmpty ? null : newQuota.trim(),
        window: newWindow.trim().isEmpty ? null : newWindow.trim(),
        apply: newApply.trim().isEmpty ? null : newApply.trim(),
      ),
      successMessage: '已保存班级字段',
    );
  }

  Widget _fieldRow(String label, String? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
        Expanded(
          child: Text(value ?? '—', style: const TextStyle(fontSize: 13)),
        ),
      ],
    ),
  );
}
