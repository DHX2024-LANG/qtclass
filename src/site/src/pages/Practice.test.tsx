import { describe, it, expect, afterEach } from 'vitest'
import { render, screen, cleanup, within } from '@testing-library/react'
import '@testing-library/jest-dom/vitest'
import App from '../App'

// 实践页：介绍实训基地的模式
describe('实践页', () => {
  it('渲染实践模式介绍', () => {
    window.history.pushState({}, '', '/practice')
    render(<App />)
    expect(screen.getByRole('heading', { level: 1, name: '实践模式' })).toBeInTheDocument()
    expect(screen.getAllByText(/实训基地/).length).toBeGreaterThan(0)
    expect(screen.getByText(/实践全程免费/)).toBeInTheDocument()
  })

  it('写明入册第一步并给出课堂班级入口', () => {
    window.history.pushState({}, '', '/practice')
    render(<App />)
    expect(screen.getByText(/入册第一步/)).toBeInTheDocument()
    expect(within(screen.getByRole('main')).getByRole('link', { name: '课堂' })).toHaveAttribute(
      'href',
      '/classroom',
    )
  })
})

afterEach(cleanup)
