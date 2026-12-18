import 'package:flutter/material.dart';

import '../../models/course.dart';
import '../../theme/studio_theme.dart';
import '../common/status_tag.dart';
import 'difficulty_badge.dart';

/// 课程概要卡片 — 课程详情页上半部分，只读资产视图。
///
/// 展示课程标签、名称、描述与有数据的元信息；
/// 不展示学习进度，不设学员 CTA，也不再用渐变宣传卡片。
class CourseHero extends StatelessWidget {
  final Course course;

  const CourseHero({super.key, required this.course});

  @override
  Widget build(BuildContext context) {
    final metaParts = <String>[
      if (course.meta.modules > 0) '${course.meta.modules} 个模块',
      if (course.meta.duration.isNotEmpty) course.meta.duration,
      if (course.meta.students > 0) '${course.meta.students} 人在学',
    ];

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
          if (course.badge.isNotEmpty || !course.online) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (course.badge.isNotEmpty)
                  DifficultyBadge(
                    label: course.badge,
                    badgeClass: course.badgeClass,
                  ),
                if (!course.online)
                  const StatusTag(label: '未上架', tone: StatusTone.warning),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Text(
            course.name,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: StudioColors.text,
            ),
          ),
          if (course.desc.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              course.desc,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: StudioColors.muted,
              ),
            ),
          ],
          if (metaParts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              metaParts.join(' / '),
              style: const TextStyle(fontSize: 13, color: StudioColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}
