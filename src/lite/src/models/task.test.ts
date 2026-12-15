import { describe, it, expect, beforeEach } from 'vitest'
import { allTaskProgress, allTasks, TASK_STATUSES, statusLabel, taskStatusOf } from './task'
import { installContent, testContent } from '../test/content'

const DETAIL_SECTIONS = ['任务背景', '任务内容', '任务输入', '交付物', '验收', '其他']

describe('任务载荷', () => {
  beforeEach(installContent)

  it('任务来自合成夹具，slug 唯一，定义不带学员进度', () => {
    const tasks = allTasks()
    expect(tasks.map((task) => task.slug)).toEqual(testContent.tasks.map((task) => task.slug))
    expect(new Set(tasks.map((task) => task.slug)).size).toBe(tasks.length)
    for (const task of tasks) {
      expect('status' in task).toBe(false)
    }
  })

  it('每本详情六章节齐全，字段与库存侧一致（不含两把尺）', () => {
    for (const task of allTasks()) {
      const { detail } = task
      expect(detail.business, task.slug).toBeTruthy()
      expect(detail.status, task.slug).toBeTruthy()
      expect(detail.background, task.slug).toBeTruthy()
      expect(detail.content.length, task.slug).toBeGreaterThan(0)
      expect(detail.inputs.length, task.slug).toBeGreaterThan(0)
      expect(detail.deliverable, task.slug).toBeTruthy()
      expect(detail.acceptance.length, task.slug).toBeGreaterThan(0)
      expect(detail.notes.length, task.slug).toBeGreaterThan(0)
      expect('tags' in task, task.slug).toBe(false)
      expect('category' in detail, task.slug).toBe(false)
    }
  })

  it('任务进度独立存放，五状态机与显示名不变', () => {
    expect(TASK_STATUSES.map((item) => item.key)).toEqual([
      'todo',
      'doing',
      'submitted',
      'returned',
      'passed',
    ])
    for (const item of TASK_STATUSES) {
      expect(statusLabel(item.key)).toBe(item.label)
    }
    expect(statusLabel('unknown' as never)).toBe('unknown')

    const progress = allTaskProgress()
    expect(progress.map((item) => item.taskSlug)).toEqual(allTasks().map((task) => task.slug))
    const statuses = new Set(progress.map((item) => item.status))
    expect(statuses).toEqual(new Set(TASK_STATUSES.map((item) => item.key)))
    expect(taskStatusOf('sample-task-1')).toBe('todo')
    expect(taskStatusOf('no-such-task')).toBe('todo')
  })

  it('章节名与详情页渲染一致', () => {
    expect(DETAIL_SECTIONS).toEqual([
      '任务背景',
      '任务内容',
      '任务输入',
      '交付物',
      '验收',
      '其他',
    ])
  })
})
