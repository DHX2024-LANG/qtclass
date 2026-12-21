import { describe, it, expect, beforeEach, vi } from 'vitest'
import { render, screen, fireEvent, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import '@testing-library/jest-dom/vitest'
import Mine from './Mine'
import Profile from './Profile'
import AppBar from '../components/AppBar'
import { EnrollmentProvider } from '../components/EnrollmentProvider'
import { AuthProvider } from 'react-quanttide-auth'
import { installContent } from '../test/content'

// 登录态走 localStorage（quanttide-auth-jwt）+ react-quanttide-auth 的 AuthProvider；账号/注册走 fetch（oauth、userinfo）
beforeEach(() => {
  localStorage.clear()
  vi.restoreAllMocks()
})

function wrap(ui: React.ReactNode) {
  return render(
    <MemoryRouter>
      <AuthProvider>{ui}</AuthProvider>
    </MemoryRouter>,
  )
}

function stubFetch(tokenResponse: unknown, userResponse: unknown) {
  return vi.fn(async (input: RequestInfo | URL) => {
    const url = String(input)
    if (url.includes('/oauth/token')) {
      return new Response(JSON.stringify(tokenResponse), { status: 200 })
    }
    if (url.includes('/userinfo')) {
      return new Response(JSON.stringify(userResponse), { status: 200 })
    }
    throw new Error(`unexpected fetch: ${url}`)
  })
}

describe('注册入口', () => {
  it('弹窗可在登录/注册间切换，注册成功直接进登录态', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn(async (input: RequestInfo | URL) => {
        const url = String(input)
        if (url.includes('/oauth/register')) {
          return new Response(JSON.stringify({ access_token: 'jwt-new' }), { status: 200 })
        }
        if (url.includes('/userinfo')) {
          return new Response(
            JSON.stringify({
              sub: 'sub-2',
              username: 'lisi',
              email: '',
              phone: '',
              nickname: 'lisi',
            }),
            { status: 200 },
          )
        }
        throw new Error(`unexpected fetch: ${url}`)
      }),
    )
    wrap(<Mine />)
    fireEvent.click(screen.getByText('登录'))
    fireEvent.click(screen.getByRole('tab', { name: '注册' }))
    expect(screen.getByRole('form', { name: '注册量潮账号' })).toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('账号（手机号/邮箱/用户名）'), { target: { value: 'lisi' } })
    fireEvent.change(screen.getByLabelText('密码'), { target: { value: 'secret123' } })
    fireEvent.click(screen.getByRole('button', { name: '注册并登录' }))

    await waitFor(() => expect(screen.getByText('lisi')).toBeInTheDocument())
    expect(localStorage.getItem('quanttide-auth-jwt')).toBe('jwt-new')
  })

  it('用户名被占用：给中文提示，不退出弹窗', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn(
        async () =>
          new Response(
            JSON.stringify({ error: 'invalid_request', error_description: 'username already registered' }),
            { status: 409 },
          ),
      ),
    )
    wrap(<Mine />)
    fireEvent.click(screen.getByText('登录'))
    fireEvent.click(screen.getByRole('tab', { name: '注册' }))
    fireEvent.change(screen.getByLabelText('账号（手机号/邮箱/用户名）'), { target: { value: 'zhangsan' } })
    fireEvent.change(screen.getByLabelText('密码'), { target: { value: 'secret123' } })
    fireEvent.click(screen.getByRole('button', { name: '注册并登录' }))

    await waitFor(() => expect(screen.getByText('这个用户名已被占用，换一个')).toBeInTheDocument())
    expect(screen.getByRole('form', { name: '注册量潮账号' })).toBeInTheDocument()
  })
})

describe('我的页（未登录）', () => {
  it('展示登录卡，不请求账号信息', () => {
    const fetchMock = vi.fn()
    vi.stubGlobal('fetch', fetchMock)
    wrap(<Mine />)
    expect(screen.getByText('登录')).toBeInTheDocument()
    expect(screen.getByText('登录后展示账号信息')).toBeInTheDocument()
    expect(fetchMock).not.toHaveBeenCalled()
  })

  it('点登录卡弹出登录窗；点遮罩关闭', () => {
    vi.stubGlobal('fetch', vi.fn())
    wrap(<Mine />)
    fireEvent.click(screen.getByText('登录'))
    expect(screen.getByRole('form', { name: '登录量潮账号' })).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: '关闭' }))
    expect(screen.queryByRole('form', { name: '登录量潮账号' })).not.toBeInTheDocument()
  })

  it('登录成功后展示账号卡（昵称+用户名），并写入 token', async () => {
    vi.stubGlobal(
      'fetch',
      stubFetch({ access_token: 'jwt-1' }, {
        sub: 'sub-1',
        username: 'zhangsan',
        email: 'z@example.com',
        phone: '13800000000',
        nickname: '张三',
      }),
    )
    wrap(<Mine />)
    fireEvent.click(screen.getByText('登录'))
    fireEvent.change(screen.getByLabelText('账号（手机号/邮箱/用户名）'), {
      target: { value: 'zhangsan' },
    })
    fireEvent.change(screen.getByLabelText('密码'), { target: { value: 'secret' } })
    fireEvent.click(screen.getByRole('button', { name: '登录' }))
    await waitFor(() => expect(screen.getByText('张三')).toBeInTheDocument())
    expect(screen.getByText('用户名：zhangsan')).toBeInTheDocument()
    expect(localStorage.getItem('quanttide-auth-jwt')).toBe('jwt-1')
    expect(screen.queryByRole('form', { name: '登录量潮账号' })).not.toBeInTheDocument()
  })

  it('登录失败展示服务端错误', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn(async () =>
        new Response(JSON.stringify({ error_description: '账号或密码错误' }), { status: 400 }),
      ),
    )
    wrap(<Mine />)
    fireEvent.click(screen.getByText('登录'))
    fireEvent.change(screen.getByLabelText('账号（手机号/邮箱/用户名）'), {
      target: { value: 'zhangsan' },
    })
    fireEvent.change(screen.getByLabelText('密码'), { target: { value: 'bad' } })
    fireEvent.click(screen.getByRole('button', { name: '登录' }))
    await waitFor(() => expect(screen.getByText('账号或密码错误')).toBeInTheDocument())
    expect(screen.getByText('登录后展示账号信息')).toBeInTheDocument()
  })

  it('已有 token 但已失效（401）：退回未登录态', async () => {
    localStorage.setItem('quanttide-auth-jwt', 'expired')
    vi.stubGlobal(
      'fetch',
      vi.fn(async () => new Response('unauthorized', { status: 401 })),
    )
    wrap(<Mine />)
    await waitFor(() => expect(screen.getByText('登录后展示账号信息')).toBeInTheDocument())
    expect(localStorage.getItem('quanttide-auth-jwt')).toBeNull()
  })

  it('意见反馈入口指向 /mine/feedback', () => {
    vi.stubGlobal('fetch', vi.fn())
    wrap(<Mine />)
    expect(screen.getByRole('link', { name: '意见反馈' })).toHaveAttribute('href', '/mine/feedback')
  })
})

describe('我的页（我报的班）', () => {
  function wrapEnrolled(ui: React.ReactNode) {
    return render(
      <MemoryRouter>
        <AuthProvider>
          <EnrollmentProvider>{ui}</EnrollmentProvider>
        </AuthProvider>
      </MemoryRouter>,
    )
  }

  function stubRoster(enrollments: unknown[]) {
    vi.stubGlobal(
      'fetch',
      vi.fn(async (input: RequestInfo | URL) => {
        const url = String(input)
        if (url.includes('/userinfo')) {
          return new Response(
            JSON.stringify({ sub: 's', username: 'zhangsan', email: '', phone: '', nickname: '张三' }),
            { status: 200 },
          )
        }
        if (url.includes('/enrollments')) {
          return new Response(JSON.stringify({ enrollments }), { status: 200 })
        }
        throw new Error(`unexpected fetch: ${url}`)
      }),
    )
  }

  it('已登录且报过名：列出班级名与状态', async () => {
    installContent()
    localStorage.setItem('quanttide-auth-jwt', 'jwt-1')
    stubRoster([{ subject: 'zhangsan', username: 'zhangsan', cohortId: 'demo-programming-1', createdAt: '2026-12-08T00:00:00Z' }])
    wrapEnrolled(<Mine />)

    await waitFor(() => expect(screen.getByText('我报的班')).toBeInTheDocument())
    expect(screen.getByText('示例编程 · 首期')).toBeInTheDocument()
    expect(screen.getByText('招生中')).toBeInTheDocument()
  })

  it('已登录没报过班：不出这个区块', async () => {
    installContent()
    localStorage.setItem('quanttide-auth-jwt', 'jwt-1')
    stubRoster([])
    wrapEnrolled(<Mine />)

    await waitFor(() => expect(screen.getByText('张三')).toBeInTheDocument())
    expect(screen.queryByText('我报的班')).toBeNull()
  })
})

describe('个人信息页', () => {
  it('展示昵称/用户名/手机号/邮箱；手机号邮箱未绑定给占位', async () => {
    localStorage.setItem('quanttide-auth-jwt', 'jwt-1')
    vi.stubGlobal(
      'fetch',
      vi.fn(async () =>
        new Response(
          JSON.stringify({ sub: 's', username: 'zhangsan', email: '', phone: '', nickname: '张三' }),
          { status: 200 },
        ),
      ),
    )
    wrap(<Profile />)
    await waitFor(() => expect(screen.getByText('张三')).toBeInTheDocument())
    expect(screen.getByText('用户名')).toBeInTheDocument()
    expect(screen.getByText('zhangsan')).toBeInTheDocument()
    expect(screen.getAllByText('未绑定').length).toBe(2)
  })

  it('加载失败给错误提示；点退出登录清 token', async () => {
    localStorage.setItem('quanttide-auth-jwt', 'jwt-1')
    vi.stubGlobal(
      'fetch',
      vi.fn(async () => new Response('boom', { status: 500 })),
    )
    wrap(<Profile />)
    await waitFor(() =>
      expect(screen.getByText('加载账号信息失败，请稍后重试')).toBeInTheDocument(),
    )
    fireEvent.click(screen.getByRole('button', { name: '退出登录' }))
    expect(localStorage.getItem('quanttide-auth-jwt')).toBeNull()
  })
})

describe('身份条（顶栏右侧）', () => {
  it('未登录给「登录」，点它去「我的」页', () => {
    vi.stubGlobal('fetch', vi.fn())
    wrap(<AppBar />)
    const me = screen.getByRole('link', { name: '登录' })
    expect(me).toHaveAttribute('href', '/mine')
  })

  it('已登录给头像字（昵称首字），同样去「我的」页', async () => {
    localStorage.setItem('quanttide-auth-jwt', 'jwt-1')
    vi.stubGlobal(
      'fetch',
      vi.fn(async () =>
        new Response(
          JSON.stringify({ sub: 's', username: 'zhangsan', email: '', phone: '', nickname: '张三' }),
          { status: 200 },
        ),
      ),
    )
    wrap(<AppBar />)
    await waitFor(() => expect(screen.getByRole('link', { name: '我的' })).toBeInTheDocument())
    expect(screen.getByText('张')).toBeInTheDocument()
  })
})
