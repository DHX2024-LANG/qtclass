// 示例：qtclass 课堂侧数据（不属于课程云内容实体）。
// course 复用课程云课程键类型。
import type { CourseKey } from 'quanttide-course'
import { currentContent } from '../services/content'

export interface Example {
  course: CourseKey
  title: string
  action: string
  url: string
  note: string
}

export function examplesOf(course: string): Example[] {
  return currentContent().examples.filter((example) => example.course === course)
}
