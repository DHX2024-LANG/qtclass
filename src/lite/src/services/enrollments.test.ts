import { describe, it, expect, afterEach, vi } from 'vitest'
import { EnrollmentError, enrollCohort, listEnrollments } from './enrollments'

function stubFetch(response: { ok: boolean; status?: number; json: () => Promise<unknown> }) {
  const mock = vi.fn(async () => response)
  vi.stubGlobal('fetch', mock)
  return mock
}

afterEach(() => {
  vi.unstubAllGlobals()
})

describe('报名服务', () => {
  it('报名带上 Bearer 与 cohortId', async () => {
    const mock = stubFetch({
      ok: true,
      status: 201,
      json: async () => ({ enrollment: { cohortId: 'demo-programming-1', createdAt: '2026-12-08T00:00:00Z' }, created: true }),
    })

    const row = await enrollCohort('jwt-1', 'demo-programming-1')

    expect(row.cohortId).toBe('demo-programming-1')
    const [url, init] = mock.mock.calls[0] as unknown as [string, RequestInit]
    expect(url).toMatch(/\/enroll$/)
    expect(init.method).toBe('POST')
    expect((init.headers as Record<string, string>).Authorization).toBe('Bearer jwt-1')
    expect(init.body).toBe(JSON.stringify({ cohortId: 'demo-programming-1' }))
  })

  it('重复报名（200 + created:false）照常当成功', async () => {
    stubFetch({
      ok: true,
      status: 200,
      json: async () => ({ enrollment: { cohortId: 'demo-programming-1', createdAt: '2026-12-01T00:00:00Z' }, created: false }),
    })

    await expect(enrollCohort('jwt-1', 'demo-programming-1')).resolves.toMatchObject({ cohortId: 'demo-programming-1' })
  })

  it('列出我的报名', async () => {
    stubFetch({ ok: true, status: 200, json: async () => ({ enrollments: [{ cohortId: 'demo-programming-1' }] }) })

    await expect(listEnrollments('jwt-1')).resolves.toHaveLength(1)
  })

  it('401 提示重新登录，409 提示不可报，502 提示唤醒', async () => {
    for (const [status, hint] of [
      [401, /重新登录/],
      [409, /不接受报名/],
      [502, /正在唤醒/],
    ] as const) {
      stubFetch({ ok: false, status, json: async () => ({}) })
      const err = await enrollCohort('jwt-1', 'demo-programming-1').catch((e: unknown) => e)
      expect(err).toBeInstanceOf(EnrollmentError)
      expect((err as EnrollmentError).message).toMatch(hint)
      expect((err as EnrollmentError).status).toBe(status)
    }
  })

  it('载荷缺 enrollment 时报格式错，不静默成功', async () => {
    stubFetch({ ok: true, status: 200, json: async () => ({}) })

    await expect(enrollCohort('jwt-1', 'demo-programming-1')).rejects.toThrow(/格式不对/)
  })
})
