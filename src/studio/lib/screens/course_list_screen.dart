import 'package:flutter/material.dart';

import '../models/course.dart';
import '../services/course_service.dart';
import '../widgets/course/course_card.dart';
import 'course_detail_screen.dart';

/// 工作台 · 课程 — 课程资产目录，只读。
class CourseListScreen extends StatefulWidget {
  const CourseListScreen({super.key, this.loader});

  /// 目录加载函数；测试注入，缺省走 provider `GET /courses`。
  final Future<void> Function()? loader;

  @override
  State<CourseListScreen> createState() => _CourseListScreenState();
}

class _CourseListScreenState extends State<CourseListScreen> {
  late final Future<void> Function() _loader =
      widget.loader ?? CourseService.load;

  bool _loading = true;
  String? _error;
  List<Course> _courses = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _loader();
      if (!mounted) return;
      setState(() {
        _courses = CourseService.all;
        _loading = false;
      });
    } on CourseServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '课程加载失败，请稍后重试';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('课程')),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) return const Center(child: Text('课程加载中…'));
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('重新加载')),
          ],
        ),
      );
    }
    if (_courses.isEmpty) return const Center(child: Text('还没有课程'));
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _courses.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final course = _courses[index];
        return CourseCard(
          course: course,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CourseDetailScreen(courseId: course.id),
            ),
          ),
        );
      },
    );
  }
}
