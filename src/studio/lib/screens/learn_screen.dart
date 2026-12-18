import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cohort_state.dart';
import '../models/enrollment.dart';
import '../models/learner.dart';
import '../models/learning_record.dart';
import '../models/review.dart';
import '../services/cohort_api.dart';
import '../services/course_service.dart';
import '../services/enrollment_api.dart';
import '../services/management_store.dart';
import 'login_screen.dart';

/// 学习 — 管理班级、学习进度和评审学习作品（v0.2.0 管理界面）。
///
/// 只有管理者这一个操作面；学员交互全部在 lite，本页不设学员入口。
/// 班级来自 provider `GET /cohorts`，编辑与迁移经 `PUT /admin/cohorts/{id}` 写回；
/// 报名数据来自 provider `GET /admin/enrollments`，本页只展示，不在本地存。
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key, this.enrollmentApi, this.cohortApi});

  /// 报名数据源；测试注入，缺省走网关。
  final EnrollmentApi? enrollmentApi;

  /// 班级数据源；测试注入，缺省走网关。
  final CohortApi? cohortApi;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('学习')),
      body: DefaultTabController(
        length: 4,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: '班级'),
                Tab(text: '名册'),
                Tab(text: '学习进度'),
                Tab(text: '评审'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _CohortTab(api: enrollmentApi, cohortApi: cohortApi),
                  _RosterTab(),
                  _RecordsTab(),
                  _ReviewsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _fmtTime(DateTime? time) {
  if (time == null) return '—';
  final d = time.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

String _fmtDate(int ms) {
  if (ms == 0) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

// ── 名册 ──

class _RosterTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<ManagementStore>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => _showAddLearnerDialog(context),
            icon: const Icon(Icons.person_add),
            label: const Text('录入学员'),
          ),
        ),
        Expanded(
          child: store.learners.isEmpty
              ? const Center(child: Text('还没有学员'))
              : ListView(
                  children: [
                    for (final l in store.learners)
                      ListTile(
                        title: Text(l.title),
                        subtitle: Text('${l.cohort} · ${l.level.label}'),
                        trailing: Chip(label: Text(l.status.label)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

Future<void> _showAddLearnerDialog(BuildContext context) async {
  final store = context.read<ManagementStore>();
  var name = '';
  var cohort = 'AI编程';
  var level = LearnerLevel.none;
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('录入学员'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(labelText: '学员展示名'),
              onChanged: (v) => name = v,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: cohort,
              decoration: const InputDecoration(labelText: '班级'),
              items: const [
                DropdownMenuItem(value: 'AI编程', child: Text('AI编程')),
                DropdownMenuItem(value: 'AI创意', child: Text('AI创意')),
                DropdownMenuItem(value: 'AI办公', child: Text('AI办公')),
              ],
              onChanged: (v) => setState(() => cohort = v ?? cohort),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<LearnerLevel>(
              initialValue: level,
              decoration: const InputDecoration(labelText: '参与度'),
              items: [
                for (final lv in LearnerLevel.values)
                  DropdownMenuItem(value: lv, child: Text(lv.label)),
              ],
              onChanged: (v) => setState(() => level = v ?? level),
            ),
          ],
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
    ),
  );
  if (saved == true && name.trim().isNotEmpty) {
    store.addLearner(
      Learner(
        id: generateId(),
        title: name.trim(),
        cohort: cohort,
        level: level,
      ),
    );
  }
}

// ── 学习记录 ──

class _RecordsTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<ManagementStore>();
    final theme = Theme.of(context);
    return Column(
      children: [
        // 课堂账读数：学习记录提交（原「两本」中的课堂一本，随旅程归入学习）
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('学习记录提交', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              for (final l in store.learners)
                Text(
                  '${l.title} · ${store.recordCountOf(l.id)} 篇'
                  ' · 最近 ${_fmtDate(store.lastSubmittedAt(l.id))}',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => _showAddRecordDialog(context),
            icon: const Icon(Icons.edit_note),
            label: const Text('录入记录'),
          ),
        ),
        Expanded(
          child: store.records.isEmpty
              ? const Center(child: Text('还没有学习记录'))
              : ListView(
                  children: [
                    for (final r in [...store.records].reversed)
                      ListTile(
                        title: Text(r.title),
                        subtitle: Text(
                          '${store.learnerById(r.learnerId)?.title ?? '未知学员'}'
                          ' · ${r.taskId} · ${_fmtDate(r.submittedAt)}',
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

Future<void> _showAddRecordDialog(BuildContext context) async {
  final store = context.read<ManagementStore>();
  var title = '';
  var taskId = '';
  var content = '';
  var learnerId = store.learners.isEmpty ? '' : store.learners.first.id;
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('录入学习记录'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                decoration: const InputDecoration(labelText: '标题，如「第 2 周学习记录」'),
                onChanged: (v) => title = v,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: learnerId,
                decoration: const InputDecoration(labelText: '学员'),
                items: [
                  for (final l in store.learners)
                    DropdownMenuItem(value: l.id, child: Text(l.title)),
                ],
                onChanged: (v) => setState(() => learnerId = v ?? learnerId),
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  labelText: '任务 id（lite task 标识）',
                ),
                onChanged: (v) => taskId = v,
              ),
              const SizedBox(height: 8),
              TextField(
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: '四要素：做了什么 / 卡点 / 怎么解决 / 待完善',
                ),
                onChanged: (v) => content = v,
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
    ),
  );
  if (saved == true && title.trim().isNotEmpty && learnerId.isNotEmpty) {
    store.addRecord(
      LearningRecord(
        id: generateId(),
        title: title.trim(),
        content: content,
        learnerId: learnerId,
        taskId: taskId.trim(),
        submittedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

// ── 评审 ──

class _ReviewsTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<ManagementStore>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: store.learners.isEmpty
                ? null
                : () => _showVerdictDialog(context),
            icon: const Icon(Icons.gavel),
            label: const Text('下结论'),
          ),
        ),
        Expanded(
          child: store.reviews.isEmpty
              ? const Center(child: Text('还没有评审结论'))
              : ListView(
                  children: [
                    for (final r in store.reviews)
                      ListTile(
                        title: Text(r.title),
                        subtitle: Text(
                          '${store.learnerById(r.learnerId)?.title ?? '未知学员'}'
                          ' · ${r.cohort} · ${_fmtDate(r.decidedAt)}',
                        ),
                        trailing: Chip(label: Text(r.verdict.label)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

Future<void> _showVerdictDialog(BuildContext context) async {
  final store = context.read<ManagementStore>();
  var learnerId = store.learners.first.id;
  var verdict = ReviewVerdict.retained;
  var content = '';
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('评审结论（三分）'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: learnerId,
                decoration: const InputDecoration(labelText: '学员'),
                items: [
                  for (final l in store.learners)
                    DropdownMenuItem(value: l.id, child: Text(l.title)),
                ],
                onChanged: (v) => setState(() => learnerId = v ?? learnerId),
              ),
              const SizedBox(height: 8),
              RadioGroup<ReviewVerdict>(
                groupValue: verdict,
                onChanged: (val) => setState(() => verdict = val ?? verdict),
                child: Column(
                  children: [
                    for (final v in ReviewVerdict.values)
                      RadioListTile<ReviewVerdict>(
                        title: Text(v.label),
                        value: v,
                      ),
                  ],
                ),
              ),
              TextField(
                maxLines: 3,
                decoration: const InputDecoration(labelText: '依据说明'),
                onChanged: (v) => content = v,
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
    ),
  );
  if (saved == true) {
    final cohort = store.learnerById(learnerId)?.cohort ?? '';
    store.addReview(
      Review(
        id: generateId(),
        title: '一周考核',
        content: content,
        learnerId: learnerId,
        cohort: cohort,
        verdict: verdict,
        decidedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

// ── 班级状态台 ──

CohortPhase? _nextPhase(CohortPhase p) {
  const order = [
    CohortPhase.recruiting,
    CohortPhase.running,
    CohortPhase.closed,
  ];
  final i = order.indexOf(p);
  return (i >= 0 && i < order.length - 1) ? order[i + 1] : null;
}

class _CohortTab extends StatefulWidget {
  const _CohortTab({this.api, this.cohortApi});

  final EnrollmentApi? api;
  final CohortApi? cohortApi;

  @override
  State<_CohortTab> createState() => _CohortTabState();
}

class _CohortTabState extends State<_CohortTab> {
  late final EnrollmentApi _api = widget.api ?? EnrollmentApi();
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
                        if (_nextPhase(c.phase) != null)
                          FilledButton.tonal(
                            onPressed: () =>
                                _transition(c, _nextPhase(c.phase)!),
                            child: Text('下一步：${_nextPhase(c.phase)!.label}'),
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
  ///
  /// 各班报名数挂在班级卡上，不另列一份班级清单。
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
              // 加载态只换文案，不放转圈动画：这一页是静态的，转圈会让界面
              // 一直在动，测试里 pumpAndSettle 也永远 settle 不下来。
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

  /// 状态条文案：加载中 / 失败在调用处拼、零人 / 共几人。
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
    var start = c.start ?? '';
    var quota = c.quota ?? '';
    var window = c.window ?? '';
    var apply = c.apply ?? '';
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
                onChanged: (v) => start = v,
              ),
              TextField(
                controller: TextEditingController(text: quota),
                decoration: const InputDecoration(labelText: '限额（无则留空）'),
                onChanged: (v) => quota = v,
              ),
              TextField(
                controller: TextEditingController(text: window),
                decoration: const InputDecoration(labelText: '报名窗口（无则留空）'),
                onChanged: (v) => window = v,
              ),
              TextField(
                controller: TextEditingController(text: apply),
                decoration: const InputDecoration(labelText: '报名条件（无则留空）'),
                onChanged: (v) => apply = v,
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
        start: start.trim().isEmpty ? null : start.trim(),
        quota: quota.trim().isEmpty ? null : quota.trim(),
        window: window.trim().isEmpty ? null : window.trim(),
        apply: apply.trim().isEmpty ? null : apply.trim(),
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
