import 'package:flutter/material.dart';

import '../../models/course.dart';

/// 模块目录 — 课程内容的组织结构选择器，不是学习步骤条。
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
                onSelected: (_) => onSelect(i),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          elevation: 0,
          color: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.dividerColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '模块 ${currentIndex + 1} · ${stage.name}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                if (stage.lessons.isEmpty)
                  const Text('还没有课时')
                else
                  for (final lesson in stage.lessons)
                    _lessonItem(theme, lesson),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _lessonItem(ThemeData theme, CourseLesson lesson) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onLessonTap(lesson),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primary.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    lesson.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (lesson.type.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      lesson.type,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (lesson.duration.isNotEmpty) ...[
                  Text(
                    lesson.duration,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
