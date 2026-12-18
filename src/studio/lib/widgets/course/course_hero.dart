import 'package:flutter/material.dart';

import '../../models/course.dart';

/// 课程概要卡片 — 工作台 · 课程的工作入口，只读资产视图。
///
/// 展示课程标签、标题、描述、元信息与「查看内容」入口；
/// 不展示学习进度，不设学员 CTA。
class CourseHero extends StatelessWidget {
  final Course course;
  final VoidCallback onOpenContent;

  const CourseHero({
    super.key,
    required this.course,
    required this.onOpenContent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final badge = '${course.icon} ${course.badge}'.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.primary,
            theme.colorScheme.primary.withValues(alpha: 0.7),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (badge.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                badge,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          if (badge.isNotEmpty) const SizedBox(height: 16),
          Text(
            course.name,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            course.desc,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '📚 ${course.meta.modules} 个模块 · ⏱ ${course.meta.duration} · '
            '${course.meta.students} 人在学',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onOpenContent,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: theme.colorScheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            icon: const Icon(Icons.menu_book, size: 18),
            label: const Text('查看内容'),
          ),
        ],
      ),
    );
  }
}
