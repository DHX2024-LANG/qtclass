// 班级：学习云实体（不属于课程云，也不属于 qtclass 内容事实源）。
// 当前由 qtclass-provider 随 /content 下发班级快照；course 复用课程云课程键类型。
import type { CourseKey } from 'quanttide-course'
import { currentContent } from '../services/content'

export type CohortStatus = 'recruiting' | 'running' | 'closed'

export interface Cohort {
  id: string
  /** 关联课程键（课程云 Course.name / 课堂课程 slug） */
  course: CourseKey
  name: string
  status: CohortStatus
  start?: string
  quota?: string
  window?: string
  apply?: string
  signup?: { label: string; href: string }
  note?: string
  sections?: { label: string; items: string[] }[]
}

export const COHORT_STATUS_LABEL: Record<CohortStatus, string> = {
  recruiting: '招生中',
  running: '进行中',
  closed: '已结课',
}

export function allCohorts(): Cohort[] {
  return currentContent().cohorts
}

export function cohortsOf(courseSlug: string): Cohort[] {
  return allCohorts().filter((item) => item.course === courseSlug)
}

export function cohortById(id: string): Cohort | undefined {
  return allCohorts().find((item) => item.id === id)
}

/**
 * 课堂卡片只展示一期时的取舍：已报名且未结课的班级优先，
 * 其次按招生中、进行中、已结课，同优先级沿用接口返回顺序。
 */
const FEATURED_RANK: Record<CohortStatus, number> = {
  recruiting: 3,
  running: 2,
  closed: 1,
}

function featuredRank(cohort: Cohort, enrolled: string[]): number {
  if (enrolled.includes(cohort.id) && cohort.status !== 'closed') return 4
  return FEATURED_RANK[cohort.status]
}

export function pickFeaturedCohort(
  cohorts: Cohort[],
  enrolled: string[] = [],
): Cohort | undefined {
  return cohorts.reduce<Cohort | undefined>((best, cohort) => {
    if (!best || featuredRank(cohort, enrolled) > featuredRank(best, enrolled)) {
      return cohort
    }
    return best
  }, undefined)
}
