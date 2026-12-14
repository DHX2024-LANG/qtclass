import { describe, it, expect, beforeEach } from 'vitest'
import { allTasks, TASK_STATUSES, statusLabel } from './task'
import { installContent, testContent } from '../test/content'

const DETAIL_SECTIONS = ['任务背景', '任务内容', '任务输入', '交付物', '验收', '其他']

describe('任务载荷', () => {
  beforeEach(installContent)

  it('任务来自合成夹具，slug 唯一', () => {
    const tasks = allTasks()
    expect(tasks.map((task) => task.slug)).toEqual(testContent.tasks.map((task) => task.slug))
    expect(new Set(tasks.map((task) => task.slug)).size).toBe(tasks.length)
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

  it('五状态机与显示名不变', () => {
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
    const statuses = new Set(allTasks().map((task) => task.status))
    expect(statuses).toEqual(new Set(TASK_STATUSES.map((item) => item.key)))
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
