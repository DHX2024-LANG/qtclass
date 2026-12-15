// 课堂课时展示契约（应用侧模型，不属于课程云事实源）。
// sourceLessonId / course 复用课程云 SDK 的类型约定；数据由 GET /content 下发。
import type { CourseKey, LessonId } from 'quanttide-course'
import { currentContent } from '../services/content'

export type LessonStatus = 'draft' | 'published'

export type LessonBlock =
  | { kind: 'note'; label: string; lines: string[] }
  | { kind: 'copy'; label: string; text: string }
  | { kind: 'code'; label?: string; lines: { tone?: 'run' | 'ok'; text: string }[] }
  | { kind: 'link'; label: string; url: string; tip?: string }
  | { kind: 'image'; label: string; src: string; alt: string; tip?: string }

export interface LessonStep {
  num: number
  title: string
  do: string
  blocks: LessonBlock[]
}

export interface Lesson {
  /** 课堂展示课时自身标识 */
  id: string
  /** 课程云 Lesson.id；课堂自主编排的课时可省略 */
  sourceLessonId?: LessonId
  /** 课时展示路由短名 */
  name: string
  /** 所属课程键（课程云 Course.name） */
  course: CourseKey
  title: string
  description: string
  status: LessonStatus
  kicker?: string
  phase?: string
  lede?: string
  steps: LessonStep[]
  tip?: string
  foot?: string
}

export function allLessons(): Lesson[] {
  return currentContent().lessons.slice().sort((a, b) => a.name.localeCompare(b.name))
}

export function getLesson(name: string): Lesson | undefined {
  return allLessons().find((item) => item.name === name)
}

export function publishedLessonsOf(courseSlug: string): Lesson[] {
  return allLessons().filter((item) => item.course === courseSlug && item.status === 'published')
}
