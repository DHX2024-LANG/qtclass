import { describe, it, expect, afterEach, beforeEach } from 'vitest'
import { render, screen, cleanup } from '@testing-library/react'
import '@testing-library/jest-dom/vitest'
import App from './App'
import { installContent } from './test/content'
import { setContentForTest } from './services/content'

// 冒烟：三个页签与压入页必须渲染可用。白屏（坏 import、渲染期崩溃、内容定位失败）会在这里失败
// 两把尺标签体系已转至 qtcloud-crowd lite，本仓不再有筛选器与任务书 Markdown
describe('页面渲染冒烟', () => {
  beforeEach(installContent)
  const routes = [
    { path: '/practice', text: '测评量潮数据 Lite' },
    { path: '/practice', text: '测评量潮咨询 Lite' },
    { path: '/practice', text: '给量潮课堂 Lite 提一个 Issue' },
    { path: '/tasks/proposal-qtclass-lite', text: '给量潮课堂 Lite 提一个 Issue' },
    { path: '/tasks/contribution-qtclass-lite', text: '给量潮课堂 Lite 提一个 PR' },
    { path: '/tasks/contribution-qtclass-site', text: '给量潮课堂 Site 提一个 PR' },
    { path: '/tasks/feedback-qtclass-site', text: '收集课堂 Site 的外部反馈' },
    { path: '/tasks/feedback-qtclass-lite', text: '收集课堂 Lite 的外部反馈' },
    { path: '/tasks/trial-qtclass-lite', text: '任务背景' },
    { path: '/', text: 'AI编程' },
    { path: '/courses/vibe-coding', text: 'Phase 1' },
    { path: '/mine', text: '登录后展示账号信息' },
  ]

  for (const { path, text } of routes) {
    it(`渲染 ${path}（${text}）`, () => {
      window.history.pushState({}, '', path)
      render(<App />)
      expect(screen.getAllByText(text).length).toBeGreaterThan(0)
    })
  }

  it('反馈页逐任务展示评语位（六任务六卡）', () => {
    window.history.pushState({}, '', '/feedback')
    render(<App />)
    expect(screen.getAllByText(/尚无评语/).length).toBe(10)
  })

  it('未知任务回实践', () => {
    window.history.pushState({}, '', '/tasks/no-such')
    render(<App />)
    expect(screen.getByText('任务未找到')).toBeInTheDocument()
  })

  it('未知路径重定向到课堂', () => {
    window.history.pushState({}, '', '/whatever')
    render(<App />)
    expect(screen.getAllByText('AI编程').length).toBeGreaterThan(0)
  })

  it('顶栏标题与底部三页签', () => {
    window.history.pushState({}, '', '/')
    render(<App />)
    expect(screen.getByRole('heading', { name: '量潮课堂' })).toBeInTheDocument()
    const nav = screen.getByRole('navigation', { name: '主导航' })
    expect(nav).toBeInTheDocument()
    for (const label of ['课堂', '实践', '我的']) {
      expect(screen.getAllByText(label).length).toBeGreaterThan(0)
    }
  })

  it('压入页隐藏底部导航', () => {
    window.history.pushState({}, '', '/tasks/trial-qtdata-lite')
    render(<App />)
    expect(screen.queryByRole('navigation', { name: '主导航' })).toBeNull()
  })

  it('实践页无筛选器（标签体系已转出），四本试用任务在架', () => {
    window.history.pushState({}, '', '/practice')
    render(<App />)
    expect(screen.queryByRole('group', { name: '需求的精确程度' })).toBeNull()
    expect(screen.queryByRole('group', { name: '验收标准的开放程度' })).toBeNull()
    expect(screen.getAllByText(/测评量潮/).length).toBe(4)
    expect(screen.queryByText(/货架当前为空/)).toBeNull()
  })
})

// 实践与课堂同构：都是 sectionHead + learnGrid + learnCard 卡片
describe('实践页与课堂页 UI 统一', () => {
  it('实践页是 learnGrid 卡片', () => {
    window.history.pushState({}, '', '/practice')
    render(<App />)
    expect(document.querySelectorAll('.learnGrid').length).toBe(1)
    expect(document.querySelectorAll('.learnCard').length).toBe(10)
    expect(screen.getByRole('heading', { name: '任务' })).toBeInTheDocument()
    expect(screen.getByText('Practice')).toBeInTheDocument()
  })

  it('实践页只列具体任务，不出类别与两把尺', () => {
    window.history.pushState({}, '', '/practice')
    render(<App />)
    for (const word of [/类别/, /模糊/, /半精确/, /封闭/, /半开放/, /网站测评/, /作品发行/]) {
      expect(screen.queryByText(word)).toBeNull()
    }
    expect(screen.getAllByRole('heading', { level: 3 })).toHaveLength(10)
  })

  it('课堂页同为 learnGrid 卡片', () => {
    window.history.pushState({}, '', '/')
    render(<App />)
    expect(document.querySelectorAll('.learnGrid').length).toBeGreaterThan(0)
    expect(document.querySelectorAll('.learnCard').length).toBeGreaterThan(0)
    expect(screen.getByText('Courses')).toBeInTheDocument()
  })

  it('实践卡片压入详情，卡片带入口行', () => {
    window.history.pushState({}, '', '/practice')
    render(<App />)
    const card = screen.getByRole('link', { name: '测评量潮数据 Lite 任务详情' })
    expect(card).toHaveClass('learnCard')
    expect(card).toHaveTextContent('任务详情 ›')
  })
})

// 任务详情：按档案结构逐字段渲染，与库存侧同构，不落 Markdown
describe('任务详情', () => {
  function openDetail() {
    window.history.pushState({}, '', '/tasks/trial-qtdata-lite')
    render(<App />)
  }

  it('六个章节齐全', () => {
    openDetail()
    expect(
      screen.getByRole('heading', { level: 1, name: '测评量潮数据 Lite' }),
    ).toBeInTheDocument()
    for (const heading of ['任务背景', '任务内容', '任务输入', '交付物', '验收', '其他']) {
      expect(screen.getByRole('heading', { level: 2, name: heading })).toBeInTheDocument()
    }
    expect(screen.getByText('业务：量潮数据 · 状态：待认领')).toBeInTheDocument()
    expect(screen.queryByText(/类别：/)).toBeNull()
    expect(screen.getByText(/首页 → 数据功能页 → 返回/)).toBeInTheDocument()
    expect(screen.getByText(/提交通道接通后开放/)).toBeInTheDocument()
  })

  it('不落 Markdown：无原始标记、无代金券与 Issue', () => {
    openDetail()
    expect(screen.queryByText(/^## /)).toBeNull()
    expect(screen.queryByText(/^- 业务/m)).toBeNull()
    expect(screen.queryByText(/立题/)).toBeNull()
    expect(screen.queryByText(/代金券/)).toBeNull()
    expect(screen.queryByText(/Issue 认领/)).toBeNull()
    expect(screen.queryByText(/四维打分/)).toBeNull()
  })

  it('带返回入口', () => {
    openDetail()
    expect(screen.getByRole('link', { name: '← 任务' })).toBeInTheDocument()
  })

  it('任务输入里的站点与仓库地址可点开，相对路径保持纯文本', () => {
    setContentForTest({
      version: 1,
      courses: [],
      cohorts: [],
      examples: [],
      lessons: [],
      tasks: [
        {
          slug: 'demo-task',
          title: '演示任务',
          description: '演示任务摘要',
          status: 'todo',
          detail: {
            business: '演示业务',
            status: '待认领',
            background: '演示背景',
            content: ['演示内容'],
            inputs: [
              '站点：demo.example.com（公开可访问）',
              '仓库：code.example.com/demo/repo',
              '对照材料：src/demo/README.md',
            ],
            deliverable: '演示交付物',
            acceptance: ['演示验收'],
            notes: ['演示备注'],
          },
        },
      ],
    })
    window.history.pushState({}, '', '/tasks/demo-task')
    render(<App />)
    const site = screen.getByRole('link', { name: 'demo.example.com' })
    expect(site).toHaveAttribute('href', 'https://demo.example.com')
    expect(site).toHaveAttribute('target', '_blank')
    expect(site).toHaveAttribute('rel', 'noreferrer')
    const repo = screen.getByRole('link', { name: 'code.example.com/demo/repo' })
    expect(repo).toHaveAttribute('href', 'https://code.example.com/demo/repo')
    expect(repo).toHaveAttribute('target', '_blank')
    expect(screen.getAllByText(/src\/demo\/README\.md/).length).toBeGreaterThan(0)
    expect(screen.queryByRole('link', { name: /README\.md/ })).toBeNull()
  })
})

afterEach(cleanup)
