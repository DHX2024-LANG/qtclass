/// 课时内容页：按课程云的 `LessonContent / Scene / Criterion` 展示课时正文与验收，
/// 数据来自 qtclass provider `/content`，与学员端模型同源。
library;

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:http/http.dart' as http;
import 'package:quanttide_course/quanttide_course.dart' as qc;

import '../services/course_content.dart';

class LessonContentScreen extends StatefulWidget {
  const LessonContentScreen({
    super.key,
    required this.courseId,
    required this.lessonId,
    this.lessonTitle,
    this.contentApiUrl,
    this.client,
  });

  final String courseId;
  final String lessonId;
  final String? lessonTitle;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              title: widget.lessonTitle ?? widget.courseId,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(child: _buildBody(theme)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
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
    final bundle = _bundle;
    if (bundle == null) {
      return const Center(child: Text('这个课时还没有课程云内容'));
    }
    return _LessonContentView(
      bundle: bundle,
      step: _step,
      onStep: (step) => setState(() => _step = step),
    );
  }
}

class _TopBar extends StatelessWidget {
  final String title;
  final VoidCallback onBack;

  const _TopBar({required this.title, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
            tooltip: '返回',
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonContentView extends StatelessWidget {
  final LessonContentBundle bundle;
  final int step;
  final ValueChanged<int> onStep;

  const _LessonContentView({
    required this.bundle,
    required this.step,
    required this.onStep,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      children: [
        Text(
          lesson.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (lesson.description != null && lesson.description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(lesson.description!, style: theme.textTheme.bodyMedium),
        ],
        const SizedBox(height: 16),
        _Progress(total: total, step: step, finished: finished),
        const SizedBox(height: 20),
        if (scene != null)
          _SceneView(scene: scene, criteria: sceneCriteria)
        else
          _AcceptanceView(lesson: lesson, criteria: lessonCriteria),
        const SizedBox(height: 20),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: step == 0 ? null : () => onStep(step - 1),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('上一步'),
            ),
            const Spacer(),
            if (finished)
              FilledButton(
                onPressed: () => onStep(0),
                child: const Text('从头再看一遍'),
              )
            else
              FilledButton(
                onPressed: () => onStep(step + 1),
                child: Text(step + 1 == total ? '做完这一步，看验收 →' : '做完这一步，下一步 →'),
              ),
          ],
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  final int total;
  final int step;
  final bool finished;

  const _Progress({
    required this.total,
    required this.step,
    required this.finished,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 4,
            children: [
              for (var i = 0; i < total; i++)
                Container(
                  width: 22,
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= step
                        ? theme.colorScheme.primary
                        : theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          finished ? '收尾' : '第 ${step + 1} / $total 步',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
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
          ),
        ),
        if (scene.videoUrl != null) ...[
          const SizedBox(height: 10),
          Text(
            '视频：${scene.videoUrl}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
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
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
        if (scene.fallback != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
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
          ),
        ),
        const SizedBox(height: 12),
        if (criteria.isNotEmpty)
          _CriteriaList(title: '课时验收', criteria: criteria)
        else
          Text('这一课没有单独的验收标准，做完最后一个场景就算完成。'),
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
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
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
