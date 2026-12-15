// 内容闸门适配：闸门组件在 react-quanttide-course 标准库（SWR 实现），本仓只注入课堂内容服务与错误文案。
// 只挡内容，不挡登录态：匿名照常浏览，认证仍在 AuthProvider。
import type { ReactNode } from 'react'
import { ContentGate as Gate } from 'react-quanttide-course'
import { ContentError, currentContent, hasContent, loadContent } from '../services/content'

function messageOf(err: unknown): string {
  if (err instanceof ContentError) {
    if (err.status === 502 || err.status === 503 || err.status === 504) {
      return '内容服务正在唤醒，稍后再试'
    }
    return err.message
  }
  return '内容加载失败，请检查网络后重试'
}

function ContentGate({ children }: { children: ReactNode }) {
  return (
    <Gate
      queryKey="qtclass:content"
      fetcher={loadContent}
      fallbackData={hasContent() ? currentContent() : undefined}
      errorMessage={messageOf}
    >
      {children}
    </Gate>
  )
}

export default ContentGate
