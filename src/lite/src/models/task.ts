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
