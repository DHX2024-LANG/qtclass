// 班级：模型与纯取法来自 quanttide-course 标准库，本仓只留基于内存内容的取法。
// 数据由 qtclass-provider 下发（GET /content 的 cohorts）
import {
  COHORT_STATUS_LABEL,
  allCohorts as allCohortsIn,
  cohortById as cohortByIdIn,
  cohortsOf as cohortsOfIn,
  type Cohort,
  type CohortStatus,
} from 'quanttide-course'
import { currentContent } from '../services/content'

export { COHORT_STATUS_LABEL }
export type { Cohort, CohortStatus }

export function allCohorts(): Cohort[] {
  return allCohortsIn(currentContent())
}

// 某门课程下的班级，按记录先后
export function cohortsOf(courseSlug: string): Cohort[] {
  return cohortsOfIn(currentContent(), courseSlug)
}

// 按 id 找班级（「我报的班」把报名记录的 cohortId 映回可读班名）；找不到返回 undefined，由调用方降级
export function cohortById(id: string): Cohort | undefined {
  return cohortByIdIn(currentContent(), id)
}
