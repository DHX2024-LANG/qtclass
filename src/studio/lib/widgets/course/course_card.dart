import 'package:flutter/material.dart';

import '../../models/course.dart';
import '../../theme/studio_theme.dart';
import '../common/status_tag.dart';
import 'difficulty_badge.dart';

/// 课程卡片 — 课程列表的目录单元。
///
/// 展示课程名称、描述、难度标签与查看入口；整张卡片可点击。
class CourseCard extends StatelessWidget {
  final Course course;
  final VoidCallback onTap;

  const CourseCard({super.key, required this.course, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: StudioColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: StudioColors.divider),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      course.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: StudioColors.text,
                      ),
                    ),
                  ),
                  if (!course.online) ...[
                    const SizedBox(width: 8),
                    const StatusTag(label: '未上架', tone: StatusTone.warning),
                  ],
                  if (course.badge.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    DifficultyBadge(
                      label: course.badge,
                      badgeClass: course.badgeClass,
                    ),
                  ],
                ],
              ),
              if (course.desc.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  course.desc,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: StudioColors.muted,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                '查看课程 ->',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: StudioColors.brand,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
