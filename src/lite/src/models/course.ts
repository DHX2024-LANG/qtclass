// 课程清单：课堂页卡片与课程主页共用的唯一来源。
// 数据由 qtclass-provider 下发（GET /content 的 courses），本仓只留形状与取法。
import { currentContent } from '../services/content'

export interface Course {
  name: string
  // 路由用的英文短名，与中文课名解耦
  slug: string
  // 课程所属的段：通识 / 学科 / 领域 / 职业（映射课程云 Course.level）
  track: string
  // 课程难度：入门 / 实训（标准字段名保留 level，语义为难度）
  level: string
  audience: string
  summary: string
  modules: string[]
  online: boolean
}

export function allCourses(): Course[] {
  return currentContent().courses
}

export function getCourse(slug: string): Course | undefined {
  return allCourses().find((item) => item.slug === slug)
}
