import { describe, it, expect, afterEach, beforeEach, vi } from 'vitest'
import { render, screen, cleanup, within } from '@testing-library/react'
import '@testing-library/jest-dom/vitest'
import App from '../App'
import { installContent, testContent } from '../test/content'
import { setContentForTest } from '../services/content'
import type { Cohort } from '../models/cohort'

const USERINFO = { sub: 'sub-1', username: 'zhangsan', email: 'zhangsan@example.com', nickname: '张三' }

function withCohorts(cohorts: Cohort[]) {
  setContentForTest({ ...testContent, cohorts })
}

function stubApi(enrollments: unknown[]) {
  vi.stubGlobal('fetch', vi.fn(async (url: string) => {
    const path = String(url)
    if (path.endsWith('/userinfo')) return { ok: true, status: 200, json: async () => USERINFO }
    if (path.endsWith('/enrollments')) return { ok: true, status: 200, json: async () => ({ enrollments }) }
    throw new Error(`未预期的请求：${path}`)
  }))
}

beforeEach(() => {
  localStorage.clear()
  installContent()
  window.history.pushState({}, '', '/')
})

afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

describe('课堂卡片在多期场景下的展示', () => {
  it('已结课排在前面时，卡片展示招生中的那期', async () => {
    withCohorts([
      { id: 'old', course: 'demo-code', name: '第一期', status: 'closed' },
      { id: 'open', course: 'demo-code', name: '第二期', status: 'recruiting' },
    ])
    stubApi([])
    render(<App />)

    const card = await screen.findByRole('link', { name: '示例编程 课程主页' })
    expect(within(card).getByText('第二期')).toBeInTheDocument()
    expect(within(card).getByText('招生中')).toBeInTheDocument()
    expect(within(card).queryByText('已结课')).toBeNull()
  })

  it('报名的是后排那期时，卡片展示它并带「已报名」', async () => {
    withCohorts([
      { id: 'open', course: 'demo-code', name: '第二期', status: 'recruiting' },
      { id: 'mine', course: 'demo-code', name: '第三期', status: 'running' },
    ])
    localStorage.setItem('quanttide-auth-jwt', 'fake-token')
    stubApi([{ cohortId: 'mine', createdAt: '2026-12-08T00:00:00Z' }])
    render(<App />)

    const card = await screen.findByRole('link', { name: '示例编程 课程主页' })
    expect(within(card).getByText('第三期')).toBeInTheDocument()
    expect(within(card).getByText('已报名')).toBeInTheDocument()
  })
})
