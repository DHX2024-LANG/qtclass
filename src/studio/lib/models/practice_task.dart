/// PracticeTask（实践）— 实践页的任务定义清单。
///
/// 数据源是 qtclass provider `GET /tasks`（聚合 qtcloud-crowd `published` 任务定义，
/// 不含学员进度）。`id` 对齐任务的 `slug`；`detail` 为只读任务定义字段。
class PracticeTask {
  final String id;
  final String title;
  final String description;
  final PracticeTaskDetail detail;

  const PracticeTask({
    required this.id,
    required this.title,
    this.description = '',
    this.detail = PracticeTaskDetail.empty,
  });

  factory PracticeTask.fromJson(Map<String, dynamic> json) => PracticeTask(
    id: json['slug'] as String? ?? '',
    title: json['title'] as String? ?? '',
    description: json['description'] as String? ?? '',
    detail: json['detail'] is Map
        ? PracticeTaskDetail.fromJson(
            Map<String, dynamic>.from(json['detail'] as Map),
          )
        : PracticeTaskDetail.empty,
  );
}

/// 实践任务的只读定义字段。
class PracticeTaskDetail {
  final String business;
  final String status;
  final String background;
  final List<String> content;
  final List<String> inputs;
  final List<String> deliverable;
  final List<String> acceptance;
  final List<String> notes;

  const PracticeTaskDetail({
    this.business = '',
    this.status = '',
    this.background = '',
    this.content = const [],
    this.inputs = const [],
    this.deliverable = const [],
    this.acceptance = const [],
    this.notes = const [],
  });

  static const empty = PracticeTaskDetail();

  factory PracticeTaskDetail.fromJson(Map<String, dynamic> json) =>
      PracticeTaskDetail(
        business: _text(json['business']),
        status: _text(json['status']),
        background: _text(json['background']),
        content: _texts(json['content']),
        inputs: _texts(json['inputs']),
        deliverable: _texts(json['deliverable']),
        acceptance: _texts(json['acceptance']),
        notes: _texts(json['notes']),
      );

  bool get isEmpty =>
      business.isEmpty &&
      status.isEmpty &&
      background.isEmpty &&
      content.isEmpty &&
      inputs.isEmpty &&
      deliverable.isEmpty &&
      acceptance.isEmpty &&
      notes.isEmpty;

  static String _text(Object? value) {
    if (value == null) return '';
    if (value is String) return value.trim();
    return value.toString();
  }

  static List<String> _texts(Object? value) {
    if (value is List) {
      return [
        for (final item in value)
          if (_text(item).isNotEmpty) _text(item),
      ];
    }
    final single = _text(value);
    return single.isEmpty ? const [] : [single];
  }
}
