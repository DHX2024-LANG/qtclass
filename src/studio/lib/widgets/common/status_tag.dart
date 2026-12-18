import 'package:flutter/material.dart';

/// 状态语义色调：不同状态不再统一处理成绿色。
enum StatusTone { neutral, info, brand, warning, danger }

/// 统一状态标签。
class StatusTag extends StatelessWidget {
  const StatusTag({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
  });

  final String label;
  final StatusTone tone;

  Color get _color => switch (tone) {
    StatusTone.info => const Color(0xFF2F6F9F),
    StatusTone.brand => const Color(0xFF397A5A),
    StatusTone.warning => const Color(0xFF9A6B1F),
    StatusTone.danger => const Color(0xFFB3403A),
    StatusTone.neutral => const Color(0xFF68756D),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: _color,
        ),
      ),
    );
  }
}
