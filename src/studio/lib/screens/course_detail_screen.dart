import 'package:flutter/material.dart';

import '../models/course.dart';
import '../services/course_service.dart';
import '../widgets/course/course_hero.dart';
import '../widgets/course/module_directory.dart';
import 'lesson_content_screen.dart';

/// 工作台 · 课程 · 课程概要与模块目录。
///
/// 课程工作空间首期是只读资产视图：概要给课程信息，模块目录给编排与课时清单，
/// 课时点击进入内容预览。不展示学习进度，不设学员入口。
class CourseDetailScreen extends StatefulWidget {
  const CourseDetailScreen({super.key, required this.courseId});

  final String courseId;

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  Course? _course;
  bool _showModules = false;
  int _moduleIndex = 0;

  @override
  void initState() {
    super.initState();
    _course = CourseService.byId(widget.courseId);
  }

  void _openLesson(CourseLesson lesson, Course course) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LessonContentScreen(
          courseId: course.id,
          lessonId: lesson.id,
          lessonTitle: lesson.title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = _course;
    return Scaffold(
      appBar: AppBar(
        title: Text(course == null ? '课程' : '课程 / ${course.name}'),
      ),
      body: SafeArea(
        child: course == null
            ? const Center(child: Text('未找到该课程'))
            : _showModules
            ? _buildModules(course)
            : _buildSummary(course),
      ),
    );
  }

  Widget _buildSummary(Course course) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('返回课程列表'),
          ),
        ),
        const SizedBox(height: 12),
        CourseHero(
          course: course,
          onOpenContent: () => setState(() => _showModules = true),
        ),
      ],
    );
  }

  Widget _buildModules(Course course) {
    final stages = course.stages;
    final index = stages.isEmpty
        ? 0
        : (_moduleIndex < stages.length ? _moduleIndex : 0);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _showModules = false),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('返回课程概要'),
          ),
        ),
        const SizedBox(height: 12),
        if (stages.isEmpty)
          const Center(child: Text('还没有模块'))
        else
          ModuleDirectory(
            stages: stages,
            currentIndex: index,
            onSelect: (i) => setState(() => _moduleIndex = i),
            onLessonTap: (lesson) => _openLesson(lesson, course),
          ),
      ],
    );
  }
}
