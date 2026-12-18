import 'package:flutter/material.dart';

import '../models/cohort_state.dart';
import '../models/enrollment.dart';
import '../services/auth_events.dart';
import '../services/cohort_api.dart';
import '../services/course_service.dart';
import '../services/enrollment_api.dart';
import '../theme/studio_theme.dart';
import '../widgets/common/state_views.dart';
import '../widgets/common/status_tag.dart';
import '../widgets/common/studio_page.dart';
import 'login_screen.dart';

String _fmtTime(DateTime? time) {
  if (time == null) return '—';
  final d = time.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

/// 工作台 · 班级详情 — 展示一个班级的开班计划、招生信息与报名情况。
///
/// 公开班级信息不需要登录即可浏览；报名名单与班级写回需要管理员身份，
/// 未登录时提示登录，不阻断公开信息。
class CohortDetailScreen extends StatefulWidget {
  const CohortDetailScreen({
    super.key,
    required this.cohortId,
    this.cohortApi,
    this.enrollmentApi,
  });

  final String cohortId;
  final CohortApi? cohortApi;
  final EnrollmentApi? enrollmentApi;

  @override
  State<CohortDetailScreen> createState() => _CohortDetailScreenState();
}

class _CohortDetailScreenState extends State<CohortDetailScreen> {
  late final CohortApi _cohortApi = widget.cohortApi ?? CohortApi();
  late final EnrollmentApi _api = widget.enrollmentApi ?? EnrollmentApi();

  CohortState? _cohort;
  bool _cohortLoading = true;
  String? _cohortError;

  EnrollmentBoard? _board;
  bool _boardLoading = true;
  String? _boardError;
  bool _needsAdmin = false;
  bool _needsLogin = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    AuthEvents.revision.addListener(_onAuthChanged);
    _loadCohort();
    _loadBoard();
  }

  @override
  void dispose() {
    AuthEvents.revision.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) _loadBoard();
  }

  Future<void> _loadCohort() async {
    setState(() {
      _cohortLoading = true;
      _cohortError = null;
    });
    try {
      final rows = await _cohortApi.fetch();
      if (!mounted) return;
      final match = rows.where((c) => c.id == widget.cohortId);
      setState(() {
        _cohort = match.isEmpty ? null : match.first;
        _cohortLoading = false;
      });
    } on CohortApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _cohortError = e.message;
        _cohortLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cohortError = '班级加载失败，请稍后重试';
        _cohortLoading = false;
      });
    }
  }

  Future<void> _loadBoard() async {
    setState(() {
      _boardLoading = true;
      _boardError = null;
    });
    try {
      final board = await _api.fetch();
      if (!mounted) return;
      setState(() {
        _board = board;
        _needsAdmin = false;
        _needsLogin = false;
        _boardLoading = false;
      });
    } on EnrollmentApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _board = null;
        _boardError = e.message;
        _needsAdmin = e.needsAdmin;
        _needsLogin = e.needsLogin;
        _boardLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _board = null;
        _boardError = '报名数据加载失败，请稍后重试';
        _boardLoading = false;
      });
    }
  }

  Future<bool> _login() async {
    final ok = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (ok == true) {
      await _loadCohort();
      await _loadBoard();
      return true;
    }
    return false;
  }

  String _labelOf(CohortState c) =>
      '${CourseService.byId(c.course)?.name ?? c.course} · ${c.name}';

  static StatusTone _toneOf(CohortPhase phase) => switch (phase) {
    CohortPhase.recruiting => StatusTone.info,
    CohortPhase.running => StatusTone.brand,
    CohortPhase.closed => StatusTone.neutral,
  };

  Future<void> _saveCohort(
    CohortState next, {
    required String successMessage,
    bool afterLogin = false,
  }) async {
    try {
      final saved = await _cohortApi.writeBack(next);
      if (!mounted) return;
      setState(() {
        _cohort = saved;
        _changed = true;
      });
      _snack(successMessage);
    } on CohortApiException catch (e) {
      if (!mounted) return;
      if (e.needsLogin && !afterLogin) {
        final ok = await _login();
        if (ok && mounted) {
          await _saveCohort(
            next,
            successMessage: successMessage,
            afterLogin: true,
          );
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
      _snack('迁移非法');
      return;
    }
    await _saveCohort(next, successMessage: '已迁移到「${to.label}」');
  }

  Future<void> _editCohort(CohortState c) async {
    final start = TextEditingController(text: c.start ?? '');
    final quota = TextEditingController(text: c.quota ?? '');
    final window = TextEditingController(text: c.window ?? '');
    final apply = TextEditingController(text: c.apply ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('编辑字段 · ${_labelOf(c)}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: start,
                decoration: const InputDecoration(labelText: '开班日期（无则留空）'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: quota,
                decoration: const InputDecoration(labelText: '限额（无则留空）'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: window,
                decoration: const InputDecoration(labelText: '报名窗口（无则留空）'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: apply,
                decoration: const InputDecoration(labelText: '报名条件（无则留空）'),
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
    String? clean(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    await _saveCohort(
      CohortState(
        id: c.id,
        course: c.course,
        name: c.name,
        phase: c.phase,
        start: clean(start),
        quota: clean(quota),
        window: clean(window),
        apply: clean(apply),
      ),
      successMessage: '已保存班级字段',
    );
  }

  Future<void> _showRoster(CohortState c) async {
    var board = _board;
    if (board == null && (_needsLogin || _needsAdmin)) {
      await _login();
      board = _board;
    }
    if (!mounted) return;
    if (board == null) {
      _snack(_boardError ?? '报名数据未加载');
      return;
    }
    final rows = board.ofCohort(c.id);
    final label = _labelOf(c);
    await showDialog<void>(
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

  Widget _fieldRow(String label, String? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: StudioColors.muted),
          ),
        ),
        Expanded(
          child: Text(
            value ?? '—',
            style: const TextStyle(fontSize: 13, color: StudioColors.text),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cohort = _cohort;
    return StudioPage(
      title: cohort == null ? '班级' : '班级 / ${_labelOf(cohort)}',
      description: '开班计划、招生与学员',
      children: [
        BackLink(
          label: '返回班级列表',
          onPressed: () => Navigator.of(context).pop(_changed),
        ),
        if (_cohortLoading)
          const LoadingView('班级加载中…')
        else if (_cohortError != null)
          ErrorView(message: _cohortError!, onRetry: _loadCohort)
        else if (cohort == null)
          const EmptyView('未找到该班级')
        else
          _buildDetail(context, cohort),
      ],
    );
  }

  Widget _buildDetail(BuildContext context, CohortState cohort) {
    final count = _board?.counts[cohort.id] ?? 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: StudioColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: StudioColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _labelOf(cohort),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: StudioColors.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusTag(label: cohort.phase.label, tone: _toneOf(cohort.phase)),
            ],
          ),
          const SizedBox(height: 10),
          _buildEnrollmentSummary(context, cohort, count),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          _fieldRow('开班', cohort.start),
          _fieldRow('限额', cohort.quota),
          _fieldRow('报名窗口', cohort.window),
          _fieldRow('报名条件', cohort.apply),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (cohort.nextPhase != null)
                FilledButton(
                  onPressed: () => _transition(cohort, cohort.nextPhase!),
                  child: Text('下一步：${cohort.nextPhase!.label}'),
                ),
              OutlinedButton(
                onPressed: () => _editCohort(cohort),
                child: const Text('编辑字段'),
              ),
              OutlinedButton(
                onPressed: () => _showRoster(cohort),
                child: const Text('看名单'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEnrollmentSummary(
    BuildContext context,
    CohortState cohort,
    int count,
  ) {
    if (_boardLoading) {
      return const Text(
        '报名加载中…',
        style: TextStyle(fontSize: 13, color: StudioColors.muted),
      );
    }
    if (_boardError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _boardError!,
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(onPressed: _loadBoard, child: const Text('重试')),
              if (_needsLogin || _needsAdmin)
                TextButton(onPressed: _login, child: const Text('管理员登录')),
            ],
          ),
        ],
      );
    }
    return Text(
      '报名 $count 人',
      style: const TextStyle(fontSize: 13, color: StudioColors.muted),
    );
  }
}
