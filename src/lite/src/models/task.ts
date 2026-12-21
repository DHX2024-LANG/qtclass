// 任务契约：任务属众包（crowd）域，不属于课程云；模型暂留课堂 Lite，
// 待 qtcloud-crowd 标准库定型后迁出复用。任务定义与学员进度分开。
import { currentContent } from '../services/content'

export type TaskStatus = 'todo' | 'doing' | 'submitted' | 'returned' | 'passed'

export const TASK_STATUSES: { key: TaskStatus; label: string }[] = [
  { key: 'todo', label: '待做' },
  { key: 'doing', label: '进行' },
  { key: 'submitted', label: '已交' },
  { key: 'returned', label: '退回' },
  { key: 'passed', label: '通过' },
]

export function statusLabel(status: TaskStatus): string {
  return TASK_STATUSES.find((item) => item.key === status)?.label ?? status
}

export interface TaskDetail {
  business: string
  /** 任务业务状态（如「待认领」），不是学员进度 */
  status: string
  background: string
  content: string[]
  inputs: string[]
  deliverable: string
  acceptance: string[]
  notes: string[]
}

/** 任务定义：不含学员进度 */
export interface Task {
  slug: string
  title: string
  description: string
  detail: TaskDetail
}

/** 任务进度：学员对某任务的完成状态 */
export interface TaskProgress {
  taskSlug: string
  status: TaskStatus
}

/** 任务提交：学员提交的成果及验收状态（预留类型，归学习云） */
export interface TaskSubmission {
  taskSlug: string
  enrollmentId: string
  status: TaskStatus
}

/** 交付物链接类型：这类任务该交 Issue 还是 PR */
export type SubmissionKind = 'Issue' | 'PR'

// 交付物类型属任务定义，不属页面。众包任务的 detail 里没有类型字段
// （deliverable 是自由文本），所以这里显式列四项，不按文案猜；
// 待 qtcloud-crowd 任务定义带上交付物类型字段后，改为读任务数据并删掉本表。
const SUBMISSION_KINDS: Record<string, SubmissionKind> = {
  'proposal-qtclass-site': 'Issue',
  'proposal-qtclass-lite': 'Issue',
  'contribution-qtclass-site': 'PR',
  'contribution-qtclass-lite': 'PR',
}

/** 任务要求的交付物链接类型；表外任务返回 undefined（页面据此不出现核对入口） */
export function submissionKindOf(slug: string): SubmissionKind | undefined {
  return SUBMISSION_KINDS[slug]
}

export function allTasks(): Task[] {
  return currentContent().tasks
}

export function allTaskProgress(): TaskProgress[] {
  return currentContent().taskProgress
}

export function taskProgressOf(slug: string): TaskProgress | undefined {
  return allTaskProgress().find((item) => item.taskSlug === slug)
}

/** 学员对某任务的当前进度；没有进度记录时按待做渲染 */
export function taskStatusOf(slug: string): TaskStatus {
  return taskProgressOf(slug)?.status ?? 'todo'
}
