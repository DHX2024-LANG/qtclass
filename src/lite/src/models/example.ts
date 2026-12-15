// 示例：模型与纯取法来自 quanttide-course 标准库，本仓只留基于内存内容的取法。
import { examplesOf as examplesOfIn, type Example } from 'quanttide-course'
import { currentContent } from '../services/content'

export type { Example }

export function examplesOf(course: string): Example[] {
  return examplesOfIn(currentContent(), course)
}
