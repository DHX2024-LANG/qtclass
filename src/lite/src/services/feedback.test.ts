import { describe, it, expect, afterEach, vi } from 'vitest'
import { FeedbackError, operationApiBase, submitFeedback } from './feedback'

function stubFetch(response: { ok: boolean; status?: number }) {
  const mock = vi.fn(async () => response)
  vi.stubGlobal('fetch', mock)
  return mock
}

afterEach(() => {
  vi.unstubAllGlobals()
})

describe('反馈服务', () => {
  it('默认提交到生产网关，带上 Bearer 与平台标记', async () => {
    const mock = stubFetch({ ok: true, status: 201 })

    await submitFeedback('jwt-1', '报名页看不出先上哪门', { business: 'qtclass', product: 'qtclass' })

    const [url, init] = mock.mock.calls[0] as unknown as [string, RequestInit]
    expect(url).toBe('https://api.quanttide.com/qtcloud-operation/feedbacks')
    expect(operationApiBase()).toBe('https://api.quanttide.com/qtcloud-operation')
    expect(init.method).toBe('POST')
    expect((init.headers as Record<string, string>).Authorization).toBe('Bearer jwt-1')
    expect(init.body).toBe(
      JSON.stringify({ content: '报名页看不出先上哪门', business: 'qtclass', product: 'qtclass' }),
    )
  })

  it('401 提示重新登录，502 提示唤醒', async () => {
    for (const [status, hint] of [
      [401, /重新登录/],
      [502, /正在唤醒/],
    ] as const) {
      stubFetch({ ok: false, status })
      const err = await submitFeedback('jwt-1', '一句话').catch((e: unknown) => e)
      expect(err).toBeInstanceOf(FeedbackError)
      expect((err as FeedbackError).message).toMatch(hint)
      expect((err as FeedbackError).status).toBe(status)
    }
  })

  it('网络不通给可读提示，不抛裸 TypeError', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn(async () => {
        throw new TypeError('Failed to fetch')
      }),
    )

    await expect(submitFeedback('jwt-1', '一句话')).rejects.toThrow(/网络不通/)
  })
})
