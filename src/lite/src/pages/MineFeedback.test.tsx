import { describe, it, expect, beforeEach, vi } from 'vitest'
import { render, screen, fireEvent, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import '@testing-library/jest-dom/vitest'
import { AuthProvider } from 'react-quanttide-auth'
import MineFeedback from './MineFeedback'

beforeEach(() => {
  localStorage.clear()
  vi.restoreAllMocks()
})

function wrap() {
  return render(
    <MemoryRouter>
      <AuthProvider>
        <MineFeedback />
      </AuthProvider>
    </MemoryRouter>,
  )
}

function stubAccount() {
  return vi.fn(async (input: RequestInfo | URL) => {
    const url = String(input)
    if (url.includes('/userinfo')) {
      return new Response(
        JSON.stringify({ sub: 'sub-1', username: 'zhangsan', email: '', phone: '', nickname: '张三' }),
        { status: 200 },
      )
    }
    if (url.endsWith('/feedbacks')) {
      return new Response('', { status: 201 })
    }
    throw new Error(`unexpected fetch: ${url}`)
  })
}

describe('意见反馈页', () => {
  it('未登录：提示登录，点按钮弹登录窗', () => {
    vi.stubGlobal('fetch', vi.fn())
    wrap()

    expect(screen.getByText('登录后提交反馈：写你的原话，我们照原话整理。')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: '登录后提交反馈' }))
    expect(screen.getByRole('form', { name: '登录量潮账号' })).toBeInTheDocument()
  })

  it('正文为空时提交按钮不可用', () => {
    localStorage.setItem('quanttide-auth-jwt', 'jwt-1')
    vi.stubGlobal('fetch', stubAccount())
    wrap()

    expect(screen.getByRole('button', { name: '提交反馈' })).toBeDisabled()
  })

  it('提交成功后清空正文并给回执', async () => {
    localStorage.setItem('quanttide-auth-jwt', 'jwt-1')
    const fetchMock = stubAccount()
    vi.stubGlobal('fetch', fetchMock)
    wrap()

    const input = screen.getByLabelText('反馈内容')
    fireEvent.change(input, { target: { value: '课程页看不出先上哪门' } })
    fireEvent.click(screen.getByRole('button', { name: '提交反馈' }))

    await waitFor(() => expect(screen.getByText('已提交，谢谢你的原话。')).toBeInTheDocument())
    expect(input).toHaveValue('')

    const call = fetchMock.mock.calls.find((args) => String(args[0]).endsWith('/feedbacks'))
    expect(call).toBeDefined()
    const [, init] = call as unknown as [string, RequestInit]
    expect((init.headers as Record<string, string>).Authorization).toBe('Bearer jwt-1')
    expect(JSON.parse(init.body as string)).toEqual({
      content: '课程页看不出先上哪门',
      business: 'qtclass',
      product: 'qtclass',
    })
  })

  it('服务端 502：给唤醒提示，正文保留', async () => {
    localStorage.setItem('quanttide-auth-jwt', 'jwt-1')
    vi.stubGlobal(
      'fetch',
      vi.fn(async (input: RequestInfo | URL) => {
        const url = String(input)
        if (url.includes('/userinfo')) {
          return new Response(
            JSON.stringify({ sub: 's', username: 'zhangsan', email: '', phone: '', nickname: '' }),
            { status: 200 },
          )
        }
        return new Response('', { status: 502 })
      }),
    )
    wrap()

    const input = screen.getByLabelText('反馈内容')
    fireEvent.change(input, { target: { value: '一句话' } })
    fireEvent.click(screen.getByRole('button', { name: '提交反馈' }))

    await waitFor(() => expect(screen.getByText('反馈服务正在唤醒，稍后再试')).toBeInTheDocument())
    expect(input).toHaveValue('一句话')
  })
})
