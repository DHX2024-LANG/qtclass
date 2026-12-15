// 课堂内容聚合载荷：provider 一次下发全量，带版本号。
// 载荷里混有课程云实体投影、学习云快照（cohorts / taskProgress）与众包/课堂侧数据；
// 类型只描述课堂 Lite 消费的形状，不改变各数据域的归属。
import type { Course } from './course'
import type { Cohort } from './cohort'
import type { Example } from './example'
import type { Lesson } from './lesson'
import type { Task, TaskProgress } from './task'

export interface Content {
  version: number
  courses: Course[]
  /** 学习云班级快照 */
  cohorts: Cohort[]
  examples: Example[]
  lessons: Lesson[]
  tasks: Task[]
  /** 学习云任务进度快照 */
  taskProgress: TaskProgress[]
}

/** 本端能渲染的内容契约版本；服务端版本不认识时不猜字段，页面给提示 */
export const SUPPORTED_CONTENT_VERSION = 2

export type ContentErrorKind = 'http' | 'network' | 'parse'

/** 内容异常：区分 HTTP 错误、网络错误与载荷解析/校验错误 */
export class ContentError extends Error {
  constructor(
    message: string,
    readonly status?: number,
    readonly kind: ContentErrorKind = 'http',
  ) {
    super(message)
  }
}
