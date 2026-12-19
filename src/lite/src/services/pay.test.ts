import { afterEach, describe, expect, it, vi } from 'vitest'
import {
  PayError,
  consumeLesson,
  getLessonQuote,
  getWallet,
  listVouchers,
} from './pay'

function mockFetch(handler: (url: string, init?: RequestInit) => { status: number; body: unknown }) {
  const fn = vi.fn(async (url: string, init?: RequestInit) => {
    const res = handler(String(url), init)
    return {
      ok: res.status >= 200 && res.status < 300,
      status: res.status,
      json: async () => res.body,
    }
  })
  vi.stubGlobal('fetch', fn)
  return fn
}

afterEach(() => {
  vi.unstubAllGlobals()
})

describe('支付服务', () => {
  it('钱包与代金券请求带 Bearer 并解析金额', async () => {
    const fetchMock = mockFetch((url) => {
      if (url.includes('/wallet/vouchers')) {
        return {
          status: 200,
          body: {
            vouchers: [
              {
                id: 1,
                amount: { amount: 10000, currency: 'CNY' },
                scope: 'all',
                status: 'issued',
                expires_at: '2026-12-31T00:00:00Z',
              },
            ],
          },
        }
      }
      return {
        status: 200,
        body: {
          id: 'acc_1',
          customer_id: 'sub-1',
          balance: { amount: 12000, currency: 'CNY' },
        },
      }
    })

    const wallet = await getWallet('token-1')
    expect(wallet.balance.amount).toBe(12000)
    expect(fetchMock).toHaveBeenCalledWith(
      expect.stringContaining('/wallet'),
      expect.objectContaining({ headers: expect.objectContaining({ Authorization: 'Bearer token-1' }) }),
    )

    const vouchers = await listVouchers('token-1')
    expect(vouchers).toHaveLength(1)
    expect(vouchers[0].amount.amount).toBe(10000)
  })

  it('课堂报价按 course+lesson 派生商品', async () => {
    const fetchMock = mockFetch(() => ({
      status: 200,
      body: {
        id: 'lesson:course-1:lesson-1',
        name: '第一课',
        scope: 'course',
        amount: { amount: 10000, currency: 'CNY' },
        active: true,
      },
    }))

    const product = await getLessonQuote('token-1', { course: 'course-1', lesson: 'lesson-1' })
    expect(product.amount.amount).toBe(10000)
    expect(String(fetchMock.mock.calls[0][0])).toContain('course=course-1')
    expect(String(fetchMock.mock.calls[0][0])).toContain('lesson=lesson-1')
  })

  it('课堂扣费走 POST /learn/consume，422 映射为余额不足', async () => {
    const fetchMock = mockFetch(() => ({ status: 201, body: { id: 'lesson-1', status: 'settled' } }))
    await consumeLesson('token-1', { course: 'course-1', lesson: 'lesson-1' })
    const init = fetchMock.mock.calls[0][1] as RequestInit
    expect(init.method).toBe('POST')
    expect(JSON.parse(String(init.body))).toMatchObject({ course: 'course-1', lesson: 'lesson-1' })

    mockFetch(() => ({ status: 422, body: { error: 'insufficient balance' } }))
    await expect(
      consumeLesson('token-1', { course: 'course-1', lesson: 'lesson-1' }),
    ).rejects.toMatchObject({ status: 422, message: '余额不足' })
    await expect(
      consumeLesson('token-1', { course: 'course-1', lesson: 'lesson-1' }),
    ).rejects.toBeInstanceOf(PayError)
  })
})
