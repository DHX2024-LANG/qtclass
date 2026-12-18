/// 课时内容预览：按课程云的 `LessonContent / Scene / Criterion` 展示课时正文与验收，
/// 数据来自 qtclass provider `/content`。作为独立全屏阅读界面，不显示工作台侧栏。
library;

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:http/http.dart' as http;
import 'package:quanttide_course/quanttide_course.dart' as qc;

import '../services/course_content.dart';
import '../theme/studio_theme.dart';

class LessonContentScreen extends StatefulWidget {
  const LessonContentScreen({
    super.key,
    required this.courseId,
    required this.lessonId,
    this.lessonTitle,
    this.courseName,
    this.moduleName,
    this.contentApiUrl,
    this.client,
  });

  final String courseId;
  final String lessonId;
  final String? lessonTitle;
  final String? courseName;
  final String? moduleName;
  final String? contentApiUrl;
  final http.Client? client;

  @override
  State<LessonContentScreen> createState() => _LessonContentScreenState();
}

class _LessonContentScreenState extends State<LessonContentScreen> {
  LessonContentBundle? _bundle;
  String? _error;
  bool _loading = true;
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LessonContentScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lessonId != widget.lessonId) {
      _step = 0;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bundle = await CourseContentService.fetchLesson(
        lessonId: widget.lessonId,
        apiUrl: widget.contentApiUrl,
        client: widget.client,
      );
      if (!mounted) return;
      setState(() {
        _bundle = bundle;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is CourseContentException
            ? error.message
            : '内容加载失败，请检查网络后重试';
        _loading = false;
      });
    }
  }

  String? get _breadcrumb {
    final course = widget.courseName?.trim() ?? '';
    final module = widget.moduleName?.trim() ?? '';
    if (course.isEmpty && module.isEmpty) return null;
    return [course, module].where((part) => part.isNotEmpty).join(' / ');
  }

  @override
  Widget build(BuildContext context) {
    final bundle = _bundle;
    final ready = !_loading && _error == null && bundle != null;
    final total = bundle?.scenes.length ?? 0;
    final finished = ready && _step >= total;

    return Scaffold(
      backgroundColor: StudioColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              label: finished ? '返回课时' : '返回课程',
              breadcrumb: finished ? null : _breadcrumb,
              onBack: finished
                  ? () => setState(() => _step = 0)
                  : () => Navigator.of(context).maybePop(),
            ),
            Expanded(child: _buildBody(context, bundle)),
            if (ready) _buildBottomBar(bundle, finished),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, LessonContentBundle? bundle) {
    final theme = Theme.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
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
    if (bundle == null) {
      return const Center(child: Text('这个课时还没有课程云内容'));
    }
    return _LessonPreview(
      bundle: bundle,
      step: _step,
      onStep: (step) => setState(() => _step = step),
      theme: theme,
    );
  }

  Widget _buildBottomBar(LessonContentBundle bundle, bool finished) {
    final total = bundle.scenes.length;
    return Container(
      decoration: const BoxDecoration(
        color: StudioColors.surface,
        border: Border(top: BorderSide(color: StudioColors.divider)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Row(
            children: finished
                ? [
                    OutlinedButton(
                      onPressed: () => setState(() => _step = 0),
                      child: const Text('返回课时'),
                    ),
                  ]
                : [
                    OutlinedButton.icon(
                      onPressed: _step == 0
                          ? null
                          : () => setState(() => _step -= 1),
                      icon: const Icon(Icons.arrow_back, size: 16),
                      label: const Text('上一步'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _step >= total
                          ? null
                          : () => setState(() => _step += 1),
                      child: const Text('下一步'),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.label,
    required this.breadcrumb,
    required this.onBack,
  });

  final String label;
  final String? breadcrumb;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: StudioColors.surface,
        border: Border(bottom: BorderSide(color: StudioColors.divider)),
      ),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: onBack,
            style: TextButton.styleFrom(
              foregroundColor: StudioColors.text,
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: Text(label),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: breadcrumb == null
                ? const SizedBox.shrink()
                : Text(
                    breadcrumb!,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: StudioColors.muted,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _LessonPreview extends StatelessWidget {
  final LessonContentBundle bundle;
  final int step;
  final ValueChanged<int> onStep;
  final ThemeData theme;

  const _LessonPreview({
    required this.bundle,
    required this.step,
    required this.onStep,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final lesson = bundle.content;
    final scenes = bundle.scenes;
    final total = scenes.length;
    final finished = step >= total;
    final scene = finished ? null : scenes[step];
    final criteriaById = {for (final item in bundle.criteria) item.id: item};

    final lessonCriteria = <qc.Criterion>[
      if (lesson.criteria.isNotEmpty)
        ...lesson.criteria
            .map((id) => criteriaById[id])
            .whereType<qc.Criterion>()
      else
        ...bundle.criteria.where((item) => item.sceneId == null),
    ];
    final sceneCriteria = (scene?.criteria ?? const <String>[])
        .map((id) => criteriaById[id])
        .whereType<qc.Criterion>()
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth > 868
            ? (constraints.maxWidth - 820) / 2
            : 24.0;
        return ListView(
          padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: 20),
          children: [
            Text(
              lesson.title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: StudioColors.text,
              ),
            ),
            if (lesson.description != null &&
                lesson.description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                lesson.description!,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: StudioColors.muted,
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (!finished && total > 0)
              Text(
                '第 ${step + 1} / $total 步',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: StudioColors.muted,
                ),
              ),
            const SizedBox(height: 14),
            if (!finished && total > 0) ...[
              _SceneNav(scenes: scenes, step: step, onStep: onStep),
              const SizedBox(height: 18),
            ],
            if (scene != null)
              _SceneView(scene: scene, criteria: sceneCriteria)
            else
              _AcceptanceView(lesson: lesson, criteria: lessonCriteria),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

class _SceneNav extends StatelessWidget {
  const _SceneNav({
    required this.scenes,
    required this.step,
    required this.onStep,
  });

  final List<qc.Scene> scenes;
  final int step;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: StudioColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: StudioColors.divider),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < scenes.length; i++)
            ChoiceChip(
              label: Text('${i + 1}. ${scenes[i].title ?? '场景 ${i + 1}'}'),
              selected: i == step,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => onStep(i),
            ),
        ],
      ),
    );
  }
}

class _SceneView extends StatelessWidget {
  final qc.Scene scene;
  final List<qc.Criterion> criteria;

  const _SceneView({required this.scene, required this.criteria});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '第 ${scene.sortOrder ?? 1} 步${scene.title == null ? '' : ' · ${scene.title}'}',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: StudioColors.text,
          ),
        ),
        if (scene.videoUrl != null) ...[
          const SizedBox(height: 10),
          Text(
            '视频：${scene.videoUrl}',
            style: const TextStyle(fontSize: 13, color: StudioColors.brand),
          ),
        ],
        if (scene.body != null && scene.body!.isNotEmpty) ...[
          const SizedBox(height: 12),
          MarkdownBody(
            data: scene.body!,
            styleSheet: MarkdownStyleSheet.fromTheme(theme),
          ),
        ],
        if (scene.steps.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final item in scene.steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('${item.order}. ${item.content}'),
            ),
        ],
        if (scene.verifyTip != null) ...[
          const SizedBox(height: 12),
          Text(
            '做完怎么确认：${scene.verifyTip}',
            style: const TextStyle(
              fontSize: 14,
              color: StudioColors.brand,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (scene.fallback != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: StudioColors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: StudioColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '卡住了 · ${scene.fallback!.title}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(scene.fallback!.description),
              ],
            ),
          ),
        ],
        if (criteria.isNotEmpty) ...[
          const SizedBox(height: 12),
          _CriteriaList(title: '这一步的验收', criteria: criteria),
        ],
      ],
    );
  }
}

class _AcceptanceView extends StatelessWidget {
  final qc.LessonContent lesson;
  final List<qc.Criterion> criteria;

  const _AcceptanceView({required this.lesson, required this.criteria});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '这一课怎么算做完',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: StudioColors.text,
          ),
        ),
        const SizedBox(height: 12),
        if (criteria.isNotEmpty)
          _CriteriaList(title: '课时验收', criteria: criteria)
        else
          const Text('这一课没有单独的验收标准，做完最后一个场景就算完成。'),
        if (lesson.method != null) ...[
          const SizedBox(height: 8),
          Text('判定方式：${lesson.method}'),
        ],
        if (lesson.onFail != null) ...[
          const SizedBox(height: 4),
          Text('没过怎么办：${lesson.onFail}'),
        ],
      ],
    );
  }
}

class _CriteriaList extends StatelessWidget {
  final String title;
  final List<qc.Criterion> criteria;

  const _CriteriaList({required this.title, required this.criteria});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: StudioColors.brand,
          ),
        ),
        const SizedBox(height: 6),
        for (final item in criteria)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('• ${item.title}'),
          ),
      ],
    );
  }
}
