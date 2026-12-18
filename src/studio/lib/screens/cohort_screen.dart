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
import 'cohort_detail_screen.dart';
import 'login_screen.dart';

/// 工作台 · 班级 — 开班计划、招生状态与报名数据（管理员）。
///
/// 班级来自 provider `GET /cohorts`，报名来自 `GET /admin/enrollments`（只读）；
/// 列表只展示班级摘要，开班字段、状态迁移与名单进入班级详情。
class CohortScreen extends StatefulWidget {
  const CohortScreen({super.key, this.enrollmentApi, this.cohortApi});

  /// 报名数据源；测试注入，缺省走网关。
  final EnrollmentApi? enrollmentApi;

  /// 班级数据源；测试注入，缺省走网关。
  final CohortApi? cohortApi;

  @override
  State<CohortScreen> createState() => _CohortScreenState();
}

class _CohortScreenState extends State<CohortScreen> {
  static const _statusLabels = <String, String>{
    'all': '全部状态',
    'recruiting': '招生中',
    'running': '进行中',
    'closed': '已结课',
  };

  late final EnrollmentApi _api = widget.enrollmentApi ?? EnrollmentApi();
  late final CohortApi _cohortApi = widget.cohortApi ?? CohortApi();
  final TextEditingController _search = TextEditingController();

  EnrollmentBoard? _board;
  List<CohortState>? _cohorts;
  String? _boardError;
  bool _needsAdmin = false;
  bool _needsLogin = false;
  bool _boardLoading = true;
  String? _cohortsError;
  bool _cohortsLoading = true;
  String _query = '';
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    AuthEvents.revision.addListener(_onAuthChanged);
    _loadCohorts();
    _loadBoard();
  }

  @override
  void dispose() {
    AuthEvents.revision.removeListener(_onAuthChanged);
    _search.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) _loadBoard();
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

  Future<void> _login() async {
    final ok = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (ok == true) await _loadBoard();
  }

  String _labelOf(CohortState c) =>
      '${CourseService.byId(c.course)?.name ?? c.course} · ${c.name}';

  static StatusTone _toneOf(CohortPhase phase) => switch (phase) {
    CohortPhase.recruiting => StatusTone.info,
    CohortPhase.running => StatusTone.brand,
    CohortPhase.closed => StatusTone.neutral,
  };

  List<CohortState> get _filtered {
    final q = _query.trim().toLowerCase();
    return [
      for (final c in _cohorts ?? const <CohortState>[])
        if ((q.isEmpty || _labelOf(c).toLowerCase().contains(q)) &&
            (_statusFilter == 'all' || c.phase.name == _statusFilter))
          c,
    ];
  }

  Future<void> _openDetail(CohortState c) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CohortDetailScreen(
          cohortId: c.id,
          cohortApi: _cohortApi,
          enrollmentApi: _api,
        ),
      ),
    );
    if (!mounted) return;
    await _loadCohorts();
    await _loadBoard();
  }

  @override
  Widget build(BuildContext context) {
    final cohorts = _cohorts;
    return StudioPage(
      title: '班级',
      description: '管理开班计划、招生和学员',
      children: [
        _enrollmentBar(context),
        const SizedBox(height: 12),
        if (cohorts != null && cohorts.isNotEmpty) ...[
          _buildToolbar(context),
          const SizedBox(height: 16),
        ],
        ..._buildBody(context),
      ],
    );
  }

  Widget _enrollmentBar(BuildContext context) {
    final board = _board;
    final total = board == null
        ? 0
        : board.counts.values.fold<int>(0, (sum, n) => sum + n);
    final String text;
    if (_boardLoading) {
      text = '报名加载中…';
    } else if (_boardError != null) {
      text = '报名加载失败：$_boardError';
    } else if (total == 0) {
      text = '还没有人报名';
    } else {
      text = '报名 $total 人 · 学员端提交，本页只读';
    }
    final isError = _boardError != null && !_boardLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  color: isError
                      ? Theme.of(context).colorScheme.error
                      : StudioColors.muted,
                ),
              ),
            ),
            TextButton(
              onPressed: _boardLoading ? null : _loadBoard,
              child: const Text('刷新'),
            ),
          ],
        ),
        if (isError)
          Wrap(
            spacing: 8,
            children: [
              TextButton(onPressed: _loadBoard, child: const Text('重试')),
              if (_needsLogin || _needsAdmin)
                FilledButton.tonal(
                  onPressed: _login,
                  child: const Text('管理员登录'),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final searchField = TextField(
      controller: _search,
      onChanged: (value) => setState(() => _query = value),
      decoration: const InputDecoration(
        hintText: '搜索班级',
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
          value: _statusFilter,
          isDense: true,
          style: const TextStyle(fontSize: 13, color: StudioColors.text),
          items: [
            for (final entry in _statusLabels.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _statusFilter = value);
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
    if (_cohorts == null) {
      if (_cohortsLoading) return const [LoadingView('班级加载中…')];
      return [
        ErrorView(message: _cohortsError ?? '班级未加载', onRetry: _loadCohorts),
      ];
    }
    final cohorts = _cohorts!;
    if (cohorts.isEmpty) return const [EmptyView('没有班级')];
    final filtered = _filtered;
    if (filtered.isEmpty) return const [EmptyView('没有匹配的班级')];

    return [
      LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 640;
          return wide ? _table(context, filtered) : _cards(context, filtered);
        },
      ),
    ];
  }

  Widget _table(BuildContext context, List<CohortState> rows) {
    return Container(
      decoration: BoxDecoration(
        color: StudioColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: StudioColors.divider),
      ),
      child: Column(
        children: [
          Container(
            color: StudioColors.background,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: _tableRow(
              context,
              label: '班级',
              start: '开班日期',
              status: '招生状态',
              header: true,
            ),
          ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            InkWell(
              onTap: () => _openDetail(rows[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: _tableRow(
                  context,
                  label: _labelOf(rows[i]),
                  start: rows[i].start ?? '—',
                  status: rows[i].phase.label,
                  tone: _toneOf(rows[i].phase),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tableRow(
    BuildContext context, {
    required String label,
    required String start,
    required String status,
    bool header = false,
    StatusTone tone = StatusTone.neutral,
  }) {
    const style = TextStyle(fontSize: 13, color: StudioColors.muted);
    return Row(
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: header
                ? const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.muted,
                  )
                : const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.text,
                  ),
          ),
        ),
        Expanded(
          flex: 2,
          child: header
              ? Text(start, style: style)
              : Text(
                  start,
                  style: const TextStyle(
                    fontSize: 13,
                    color: StudioColors.text,
                  ),
                ),
        ),
        Expanded(
          flex: 2,
          child: header
              ? Text(status, style: style)
              : Align(
                  alignment: Alignment.centerLeft,
                  child: StatusTag(label: status, tone: tone),
                ),
        ),
        SizedBox(
          width: 72,
          child: header
              ? Text('操作', style: style)
              : const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '查看 ->',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: StudioColors.brand,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _cards(BuildContext context, List<CohortState> rows) {
    return Column(
      children: [
        for (final c in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: StudioColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: StudioColors.divider),
              ),
              child: InkWell(
                onTap: () => _openDetail(c),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _labelOf(c),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: StudioColors.text,
                              ),
                            ),
                          ),
                          StatusTag(
                            label: c.phase.label,
                            tone: _toneOf(c.phase),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            '开班：${c.start ?? '—'}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: StudioColors.muted,
                            ),
                          ),
                          const Spacer(),
                          const Text(
                            '查看 ->',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: StudioColors.brand,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
