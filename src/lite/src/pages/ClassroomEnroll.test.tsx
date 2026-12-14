import { describe, it, expect, afterEach, beforeEach, vi } from 'vitest'
import { render, screen, cleanup, fireEvent, waitFor, within } from '@testing-library/react'
import '@testing-library/jest-dom/vitest'
import App from '../App'
import { installContent } from '../test/content'

const USERINFO = { sub: 'sub-1', username: 'zhangsan', email: 'zhangsan@example.com', nickname: '张三' }

/** 按路径分派的 fetch 桩：内容已塞内存，这里只接身份与报名两类请求 */
function stubApi(handlers: { enrollments?: unknown[]; enroll?: () => { status: number; body: unknown } }) {
  const mock = vi.fn(async (url: string) => {
    const path = String(url)
    if (path.endsWith('/userinfo')) {
      return { ok: true, status: 200, json: async () => USERINFO }
    }
    if (path.endsWith('/enrollments')) {
      return { ok: true, status: 200, json: async () => ({ enrollments: handlers.enrollments ?? [] }) }
    }
    if (path.endsWith('/enroll')) {
      const res = handlers.enroll?.() ?? { status: 201, body: {} }
      return { ok: res.status < 400, status: res.status, json: async () => res.body }
    }
    throw new Error(`未预期的请求：${path}`)
  })
  vi.stubGlobal('fetch', mock)
  return mock
}

function login() {
  localStorage.setItem('quanttide-auth-jwt', 'fake-token')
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

describe('课堂页已报名标志（报名状态回流）', () => {
  it('已登录且报过名：报了的那张班级卡带「已报名」', async () => {
    login()
    stubApi({ enrollments: [{ cohortId: 'demo-programming-1', createdAt: '2026-12-08T00:00:00Z' }] })
    render(<App />)

    const card = await screen.findByRole('link', { name: '示例编程 课程主页' })
    await waitFor(() => expect(within(card).getByText('已报名')).toBeInTheDocument())
    // 班级状态照常并列显示，报名标志不顶掉它
    expect(within(card).getByText('招生中')).toBeInTheDocument()
  })

  it('未登录：不请求名单，卡上也没有「已报名」', async () => {
    const mock = stubApi({})
    render(<App />)

    await screen.findByRole('link', { name: '示例编程 课程主页' })
    expect(screen.queryByText('已报名')).toBeNull()
    expect(mock.mock.calls.some(([url]) => String(url).endsWith('/enrollments'))).toBe(false)
  })

  it('在课程页报完名，返回课堂页卡片立刻带标志（同源名单，不重新拉）', async () => {
    login()
    const mock = stubApi({
      enrollments: [],
      enroll: () => ({
        status: 201,
        body: {
          enrollment: { cohortId: 'demo-programming-1', createdAt: '2026-12-08T00:00:00Z' },
          created: true,
        },
      }),
    })
    render(<App />)

    // 从课堂页点卡进课程页（走路由压栈，返回键才有历史可退）
    fireEvent.click(await screen.findByRole('link', { name: '示例编程 课程主页' }))
    fireEvent.click(await screen.findByRole('button', { name: '报名这个班' }))
    await waitFor(() => expect(screen.getByText('已报名')).toBeInTheDocument())

    // 返回课堂页：同一次登录态里名单还在，标志应直接出现，不重新拉
    const before = mock.mock.calls.filter(([url]) => String(url).endsWith('/enrollments')).length
    fireEvent.click(screen.getByRole('button', { name: '返回' }))
    const card = await screen.findByRole('link', { name: '示例编程 课程主页' })
    await waitFor(() => expect(within(card).getByText('已报名')).toBeInTheDocument())
    const after = mock.mock.calls.filter(([url]) => String(url).endsWith('/enrollments')).length
    expect(after).toBe(before)
  })
})
