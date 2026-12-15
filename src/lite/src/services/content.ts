// 内容服务：课堂 Lite 只留壳，课程、班级、示例、课时、任务全部由 qtclass-provider 下发。
// 内容契约与客户端在 quanttide-course 标准库，本仓只保留内存缓存与装载入口。
import {
  ClassroomClient,
  ContentError,
  SUPPORTED_CONTENT_VERSION,
  type Content,
} from 'quanttide-course'

export const API_BASE_URL: string =
  import.meta.env.VITE_QTCLASS_API_BASE_URL ?? 'http://localhost:8080'

export { ContentError, SUPPORTED_CONTENT_VERSION }
export type { Content }

const client = new ClassroomClient({ baseUrl: API_BASE_URL })

let loaded: Content | null = null
let inflight: Promise<Content> | null = null

/** 已装载的内容；页面在 ContentGate 之后调用，未装载即编程错误 */
export function currentContent(): Content {
  if (!loaded) {
    throw new Error('内容尚未装载：页面必须在 ContentGate 内渲染')
  }
  return loaded
}

/** 内容是否已装载（闸门据此跳过骨架，测试据此同步渲染） */
export function hasContent(): boolean {
  return loaded !== null
}

/** 测试清场：把内存内容与在途请求一起清掉，用例之间互不影响 */
export function resetContentForTest(): void {
  loaded = null
  inflight = null
}

/** 测试注入：绕过网络，直接给夹具内容 */
export function setContentForTest(content: Content): void {
  loaded = content
  inflight = null
}

/** 装载内容：并发调用合并成一次请求，装好后复用 */
export function loadContent(): Promise<Content> {
  if (loaded) {
    return Promise.resolve(loaded)
  }
  if (!inflight) {
    inflight = client
      .fetchContent()
      .then((content) => {
        loaded = content
        return content
      })
      .finally(() => {
        inflight = null
      })
  }
  return inflight
}

/** 重试入口：清掉内存内容与在途请求，重新拉取 */
export function reloadContent(): Promise<Content> {
  loaded = null
  inflight = null
  return loadContent()
}
