import { describe, it, expect, afterEach, beforeEach, vi } from 'vitest'
import { render, screen, cleanup } from '@testing-library/react'
import '@testing-library/jest-dom/vitest'
import App from '../App'
import { installContent } from '../test/content'

const USERINFO = { sub: 'sub-1', username: 'zhangsan', nickname: '张三' }

function stubPay() {
  const mock = vi.fn(async (url: string) => {
    const path = String(url)
    if (path.endsWith('/userinfo')) {
      return { ok: true, status: 200, json: async () => USERINFO }
    }
    if (path.endsWith('/enrollments')) {
      return { ok: true, status: 200, json: async () => ({ enrollments: [] }) }
    }
    if (path.endsWith('/wallet/vouchers')) {
      return {
        ok: true,
        status: 200,
        json: async () => ({
          vouchers: [
            {
              id: 7,
              amount: { amount: 10000, currency: 'CNY' },
              scope: 'all',
              status: 'issued',
              expires_at: '2026-12-31T00:00:00Z',
            },
          ],
        }),
      }
    }
    if (path.includes('/wallet/transactions')) {
      return {
        ok: true,
        status: 200,
        json: async () => ({
          transactions: [
            {
              id: 1,
              type: 'consume',
              amount: { amount: 10000, currency: 'CNY' },
              balance_after: { amount: 2000, currency: 'CNY' },
              created_at: '2026-12-19T00:00:00Z',
            },
          ],
        }),
      }
    }
    if (path.endsWith('/wallet')) {
      return {
        ok: true,
        status: 200,
        json: async () => ({
          id: 'acc_1',
          customer_id: 'sub-1',
          balance: { amount: 12000, currency: 'CNY' },
        }),
      }
    }
    throw new Error(`未预期的请求：${path}`)
  })
  vi.stubGlobal('fetch', mock)
  return mock
}

beforeEach(() => {
  localStorage.clear()
  installContent()
})

afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

describe('我的钱包', () => {
  it('展示余额、代金券与消费流水', async () => {
    localStorage.setItem('quanttide-auth-jwt', 'fake-token')
    stubPay()
    window.history.pushState({}, '', '/mine/wallet')
    render(<App />)

    expect(await screen.findByText('¥120.00')).toBeInTheDocument()
    expect(await screen.findByText('我的代金券（1 张）')).toBeInTheDocument()
    expect(screen.getAllByText('¥100.00').length).toBeGreaterThan(0)
    expect(screen.getByText('可使用')).toBeInTheDocument()
    expect(screen.getByText('消费')).toBeInTheDocument()
  })
})
