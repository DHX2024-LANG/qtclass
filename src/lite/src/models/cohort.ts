// 班级：课程主页与课堂卡片共用。数据由 qtclass-provider 下发（GET /content 的 cohorts）
import { currentContent } from '../services/content'

export type CohortStatus = 'recruiting' | 'running' | 'closed'

export interface Cohort {
  // 班级唯一标识，如 'ai-programming-1'
  id: string
  // 关联课程的路由短名，与 courses.slug 同源
  course: string
  // 期名，如「首期」
  name: string
  status: CohortStatus
  // 开班日期，如「11 月 25 日」；没有事实不写
  start?: string
  // 限额，如「免费 3~5 名 · 付费 15 名」；没有事实就不写
  quota?: string
  // 报名窗口，如「每月 20 日至次月 10 日」
  window?: string
  // 报名条件：按新规则交成品，如「按第 1 课交成品：…附一段制作说明」
  apply?: string
  // 报名入口；没有事实就省略
  signup?: { label: string; href: string }
  // 补充说明，如淘汰标准的公告指针
  note?: string
  // 学习管理信息分组：组织与晋升、结课与证明、交作业一类，按标签成组渲染
  sections?: { label: string; items: string[] }[]
}

export function allCohorts(): Cohort[] {
  return currentContent().cohorts
}

export const COHORT_STATUS_LABEL: Record<CohortStatus, string> = {
  recruiting: '招生中',
  running: '进行中',
  closed: '已结课',
}

// 某门课程下的班级，按记录先后
export function cohortsOf(courseSlug: string): Cohort[] {
  return allCohorts().filter((item) => item.course === courseSlug)
}

// 按 id 找班级（「我报的班」把报名记录的 cohortId 映回可读班名）；找不到返回 undefined，由调用方降级
export function cohortById(id: string): Cohort | undefined {
  return allCohorts().find((item) => item.id === id)
}
