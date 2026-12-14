// 闸门与降级：内容没到时给骨架、失败给提示可重试、块类型不认识时不整页崩
import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest'
import { render, screen, fireEvent } from '@testing-library/react'
import '@testing-library/jest-dom/vitest'
import App from '../App'
import { testContent } from '../test/content'
import { resetContentForTest, setContentForTest } from '../services/content'

describe('内容闸门', () => {
  beforeEach(() => {
    vi.unstubAllGlobals()
    resetContentForTest()
  })

  afterEach(() => {
    vi.unstubAllGlobals()
  })

  it('装载中给骨架，不给白屏', () => {
    // 永不 resolve 的请求：一直停在装载中
    vi.stubGlobal('fetch', vi.fn(() => new Promise(() => {})))
    window.history.pushState({}, '', '/classroom')
    render(<App />)
    expect(screen.getByText('正在加载课程内容…')).toBeInTheDocument()
  })

  it('网关 504 提示正在唤醒，点重试后恢复', async () => {
    const mock = vi
      .fn()
      .mockResolvedValueOnce({ ok: false, status: 504, json: () => Promise.resolve({}) })
      .mockResolvedValueOnce({ ok: true, status: 200, json: () => Promise.resolve(testContent) })
    vi.stubGlobal('fetch', mock)
    window.history.pushState({}, '', '/classroom')
    render(<App />)

    expect(await screen.findByText('内容服务正在唤醒，稍后再试')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: '重新加载' }))
    expect(await screen.findByText('示例创意')).toBeInTheDocument()
    expect(mock).toHaveBeenCalledTimes(2)
  })

  it('版本不兼容：说清版本号，不猜字段', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue({
        ok: true,
        status: 200,
        json: () => Promise.resolve({ ...testContent, version: 99 }),
      }),
    )
    window.history.pushState({}, '', '/classroom')
    render(<App />)
    expect(await screen.findByText(/内容版本 99 与本端不兼容/)).toBeInTheDocument()
  })
})

describe('未知块降级', () => {
  beforeEach(resetContentForTest)

  afterEach(() => {
    vi.unstubAllGlobals()
  })

  it('课时里出现本端不认识的块：跳过并明示，其余步骤照常渲染', () => {
    const lesson = testContent.lessons.find((item) => item.name === 'code-01-first')
    if (!lesson) throw new Error('夹具缺 code-01-first 课时')
    const withUnknown = {
      ...testContent,
      lessons: testContent.lessons.map((item) =>
        item.name === 'code-01-first'
          ? {
              ...item,
              steps: [
                {
                  ...item.steps[0],
                  blocks: [
                    ...item.steps[0].blocks,
                    { kind: 'future-block', label: '未来块' } as unknown as (typeof item.steps)[0]['blocks'][number],
                  ],
                },
                ...item.steps.slice(1),
              ],
            }
          : item,
      ),
    }
    setContentForTest(withUnknown)

    window.history.pushState({}, '', '/lessons/code-01-first')
    render(<App />)
    expect(screen.getAllByText('这一块内容需要更新版本才能查看').length).toBeGreaterThan(0)
    // 页面其余部分还在：课时标题仍渲染
    expect(screen.getAllByRole('heading', { level: 1 }).length).toBeGreaterThan(0)
  })
})
