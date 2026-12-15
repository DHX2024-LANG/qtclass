// 任务契约：任务定义与学员进度分开（模型与状态机来自 quanttide-course 标准库）。
// 数据由 qtclass-provider 下发（GET /content 的 tasks 与 taskProgress）
import {
  TASK_STATUSES,
  allTaskProgress as allTaskProgressIn,
  allTasks as allTasksIn,
  statusLabel,
  taskProgressOf as taskProgressOfIn,
  type Task,
  type TaskDetail,
  type TaskProgress,
  type TaskStatus,
} from 'quanttide-course'
import { currentContent } from '../services/content'

export { TASK_STATUSES, statusLabel }
export type { Task, TaskDetail, TaskProgress, TaskStatus }

export function allTasks(): Task[] {
  return allTasksIn(currentContent())
}

export function allTaskProgress(): TaskProgress[] {
  return allTaskProgressIn(currentContent())
}

export function taskProgressOf(slug: string): TaskProgress | undefined {
  return taskProgressOfIn(currentContent(), slug)
}

/** 学员对某任务的当前进度；没有进度记录时按待做渲染 */
export function taskStatusOf(slug: string): TaskStatus {
  return taskProgressOf(slug)?.status ?? 'todo'
}
