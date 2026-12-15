// 课堂课时：应用侧展示元数据 + 课程云课时内容（LessonContent / Scene / Criterion）与课堂侧块结构。
// 内容实体归课程云；课堂只保留上架状态、阶段与页眉页脚等展示字段。
import type { Criterion, CourseKey, LessonContent, LessonId, Scene } from 'quanttide-course'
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
  status: LessonStatus
  kicker?: string
  phase?: string
  lede?: string
  tip?: string
  foot?: string
  /** 课程云课时内容 */
  content: LessonContent
  /** 课程云场景，按 sortOrder 升序 */
  scenes: Scene[]
  /** 课程云验收标准：课时级 + 场景级 */
  criteria: Criterion[]
  /** 课堂侧分步正文（应用侧展示块） */
  steps: LessonStep[]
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
