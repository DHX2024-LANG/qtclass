import 'package:flutter/material.dart';

import '../models/course.dart';
import '../services/course_service.dart';
import '../widgets/common/state_views.dart';
import '../widgets/common/studio_page.dart';
import '../widgets/course/course_hero.dart';
import '../widgets/course/module_directory.dart';
import 'lesson_content_screen.dart';

/// 工作台 · 课程详情 — 课程概要与模块目录合并为一个页面。
///
/// 课程工作空间首期是只读资产视图：概要给课程信息，模块目录给编排与课时清单，
/// 点击课时进入独立全屏的课时预览。不展示学习进度，不设学员入口。
class CourseDetailScreen extends StatefulWidget {
  const CourseDetailScreen({super.key, required this.courseId});

  final String courseId;

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  Course? _course;
  int _moduleIndex = 0;

  @override
  void initState() {
    super.initState();
    _course = CourseService.byId(widget.courseId);
  }

  void _openLesson(CourseLesson lesson, Course course) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => LessonContentScreen(
          courseId: course.id,
          lessonId: lesson.id,
          lessonTitle: lesson.title,
          courseName: course.name,
          moduleName: '模块 ${_moduleIndex + 1}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = _course;
    if (course == null) {
      return StudioPage(
        title: '课程',
        description: '课程概要与内容目录',
        children: [
          BackLink(
            label: '返回课程列表',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const EmptyView('未找到该课程'),
        ],
      );
    }
    final stages = course.stages;
    final index = stages.isEmpty
        ? 0
        : (_moduleIndex < stages.length ? _moduleIndex : 0);

    return StudioPage(
      title: '课程 / ${course.name}',
      description: '课程概要与内容目录',
      children: [
        BackLink(
          label: '返回课程列表',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        CourseHero(course: course),
        const SizedBox(height: 24),
        const SectionTitle('课程内容'),
        if (stages.isEmpty)
          const EmptyView('还没有模块')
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
