// 课程卡片：模型来自 quanttide-course 标准库，本仓只留取法。
// 数据由 qtclass-provider 下发（GET /content 的 courses）
import {
  allClassroomCourses,
  classroomCourseBySlug,
  type ClassroomCourse as Course,
} from 'quanttide-course'
import { currentContent } from '../services/content'

export type { Course }

export function allCourses(): Course[] {
  return allClassroomCourses(currentContent())
}

export function getCourse(slug: string): Course | undefined {
  return classroomCourseBySlug(currentContent(), slug)
}
