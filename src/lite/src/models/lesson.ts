// 课时契约：模型来自 quanttide-course 标准库，本仓只留基于内存内容的取法。
// 数据由 qtclass-provider 下发（GET /content 的 lessons）
import {
  allClassroomLessons,
  classroomLessonByName,
  publishedClassroomLessonsOf,
  type ClassroomLesson as Lesson,
  type LessonBlock,
  type LessonStatus,
  type LessonStep,
} from 'quanttide-course'
import { currentContent } from '../services/content'

export type { Lesson, LessonBlock, LessonStatus, LessonStep }

// 课时内容库：provider 一次下发全量，按 name 排序（顺序靠课时名前缀）
export function allLessons(): Lesson[] {
  return allClassroomLessons(currentContent())
}

export function getLesson(name: string): Lesson | undefined {
  return classroomLessonByName(currentContent(), name)
}

// 某门课程下已发布的课时，课程清单卡用它出入口；draft 不对外
export function publishedLessonsOf(courseSlug: string): Lesson[] {
  return publishedClassroomLessonsOf(currentContent(), courseSlug)
}
