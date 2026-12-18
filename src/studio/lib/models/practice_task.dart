/// PracticeTask（实践项目）— 众包屏的项目清单。
///
/// 数据源是 qtclass provider `GET /tasks`（`crowd/tasks.json` 的任务定义，
/// 不含学员进度）。`id` 对齐任务的 `slug`。
class PracticeTask {
  final String id;
  final String title;
  final String description;

  const PracticeTask({
    required this.id,
    required this.title,
    this.description = '',
  });

  factory PracticeTask.fromJson(Map<String, dynamic> json) => PracticeTask(
    id: json['slug'] as String? ?? '',
    title: json['title'] as String? ?? '',
    description: json['description'] as String? ?? '',
  );
}
