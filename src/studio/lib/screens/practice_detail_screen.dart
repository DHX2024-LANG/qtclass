import 'package:flutter/material.dart';

import '../models/practice_task.dart';
import '../theme/studio_theme.dart';
import '../widgets/common/status_tag.dart';
import '../widgets/common/studio_page.dart';

/// 工作台 · 实践详情 — 任务定义只读视图。
class PracticeDetailScreen extends StatelessWidget {
  const PracticeDetailScreen({super.key, required this.task});

  final PracticeTask task;

  @override
  Widget build(BuildContext context) {
    final detail = task.detail;
    return StudioPage(
      title: '实践 / ${task.id}',
      description: '任务定义只读',
      children: [
        BackLink(
          label: '返回实践',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        Container(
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
                      task.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: StudioColors.text,
                      ),
                    ),
                  ),
                  if (detail.status.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    StatusTag(label: detail.status, tone: StatusTone.info),
                  ],
                ],
              ),
              if (task.description.isNotEmpty && detail.background.isEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  task.description,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: StudioColors.muted,
                  ),
                ),
              ],
              if (detail.business.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  '业务：${detail.business}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: StudioColors.muted,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 14),
              if (detail.isEmpty)
                const Text(
                  '暂无更多任务定义',
                  style: TextStyle(fontSize: 13, color: StudioColors.muted),
                )
              else ...[
                if (detail.background.isNotEmpty)
                  _FieldSection(title: '背景', lines: [detail.background]),
                if (detail.content.isNotEmpty)
                  _FieldSection(title: '内容', lines: detail.content),
                if (detail.inputs.isNotEmpty)
                  _FieldSection(title: '输入', lines: detail.inputs),
                if (detail.deliverable.isNotEmpty)
                  _FieldSection(title: '交付物', lines: detail.deliverable),
                if (detail.acceptance.isNotEmpty)
                  _FieldSection(title: '验收', lines: detail.acceptance),
                if (detail.notes.isNotEmpty)
                  _FieldSection(title: '备注', lines: detail.notes),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _FieldSection extends StatelessWidget {
  const _FieldSection({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: StudioColors.text,
            ),
          ),
          const SizedBox(height: 4),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                line,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: StudioColors.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
