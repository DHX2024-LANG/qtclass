// 课堂课程卡片：qtclass-provider 课堂展示投影（应用侧模型，不属于课程云事实源）。
// 课程键与来源 ID 复用课程云 SDK 的类型约定；数据由 GET /content 下发。
import type { CourseId, CourseKey, Level } from 'quanttide-course'
import { currentContent } from '../services/content'

/** 课堂难度：入门 / 进阶 / 实训（与段位 Level 不同） */
export type Difficulty = '入门' | '进阶' | '实训'

export interface Course {
  /** 课堂展示课程自身标识（当前与 slug 同值） */
  id: string
  /** 课程云 Course.id；课堂自主课程可省略 */
  sourceCourseId?: CourseId
  /** 显示名（来自课程云 Course.title） */
  name: string
  /** 路由短名（课程键，对应课程云 Course.name） */
  slug: CourseKey
  /** 段：通识 / 学科 / 领域 / 职业 */
  track: Level
  /** 难度 */
  level: Difficulty
  audience: string
  /** 课程简介（课程云 Course.description） */
  description: string
  /** 模块展示名列表，不是模块 ID */
  modules: string[]
  online: boolean
}

export function allCourses(): Course[] {
  return currentContent().courses
}

export function getCourse(slug: string): Course | undefined {
  return allCourses().find((item) => item.slug === slug)
}
