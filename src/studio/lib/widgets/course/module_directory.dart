import 'package:flutter/material.dart';

import '../../models/course.dart';
import '../../theme/studio_theme.dart';

/// 模块目录 — 课程内容的组织结构：模块导航 + 当前模块课时清单。
///
/// 模块与课时属于内容组织结构，可以有顺序，但顺序不等于学习进度。
class ModuleDirectory extends StatelessWidget {
  final List<CourseStage> stages;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final ValueChanged<CourseLesson> onLessonTap;

  const ModuleDirectory({
    super.key,
    required this.stages,
    required this.currentIndex,
    required this.onSelect,
    required this.onLessonTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (stages.isEmpty) return const SizedBox.shrink();
    final stage = stages[currentIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < stages.length; i++)
              ChoiceChip(
                label: Text('模块 ${i + 1}'),
                tooltip: stages[i].name,
                selected: i == currentIndex,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onSelect(i),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: StudioColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: StudioColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Text(
                  '模块 ${currentIndex + 1} · ${stage.name}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: StudioColors.text,
                  ),
                ),
              ),
              if (stage.lessons.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Text(
                    '还没有课时',
                    style: TextStyle(fontSize: 13, color: StudioColors.muted),
                  ),
                )
              else
                for (var i = 0; i < stage.lessons.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  _lessonItem(context, stage.lessons[i]),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _lessonItem(BuildContext context, CourseLesson lesson) {
    return InkWell(
      onTap: () => onLessonTap(lesson),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: StudioColors.brand,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                lesson.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: StudioColors.text,
                ),
              ),
            ),
            if (lesson.type.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: StudioColors.brand.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  lesson.type,
                  style: const TextStyle(
                    fontSize: 11,
                    color: StudioColors.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: StudioColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}
