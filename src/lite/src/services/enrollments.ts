// 报名服务：班级报名与「我报了哪些班」。身份走后端（provider 拿 Bearer 转 qtcloud-auth 核对），
// 本端不解析 token、不猜用户 id——报名人由服务端回填。
import { API_BASE_URL } from './content'

/** 报名记录：学习云实体（本仓只用到列表与报名两个服务端返回形状） */
export interface Enrollment {
  subject: string
  username: string
  cohortId: string
  createdAt: string
}

/** 报名异常：未登录、班级不可报、网关不可用等；message 直接可展示 */
export class EnrollmentError extends Error {
  constructor(
    message: string,
    readonly status?: number,
  ) {
    super(message)
  }
}

async function request(path: string, token: string, init?: RequestInit): Promise<unknown> {
  const resp = await fetch(`${API_BASE_URL}${path}`, {
    ...init,
    headers: {
      ...(init?.headers ?? {}),
      Authorization: `Bearer ${token}`,
      ...(init?.body ? { 'Content-Type': 'application/json' } : {}),
    },
  })
  if (!resp.ok) {
    throw new EnrollmentError(messageOf(resp.status), resp.status)
  }
  return resp.json()
}

function messageOf(status: number): string {
  switch (status) {
    case 401:
      return '登录已失效，请重新登录'
    case 404:
      return '这个班不存在了，刷新页面看看'
    case 409:
      return '这个班当前不接受报名'
    case 502:
    case 503:
    case 504:
      return '身份服务正在唤醒，稍后再试'
    default:
      return '报名没成功，请稍后再试'
  }
}

/** 我的报名列表（判断「已报名」用） */
export async function listEnrollments(token: string): Promise<Enrollment[]> {
  const body = (await request('/enrollments', token)) as { enrollments?: Enrollment[] }
  if (!Array.isArray(body.enrollments)) {
    throw new EnrollmentError('报名数据格式不对')
  }
  return body.enrollments
}

/** 报名一个班；重复报名不报错，服务端返回既有记录 */
export async function enrollCohort(token: string, cohortId: string): Promise<Enrollment> {
  const body = (await request('/enroll', token, {
    method: 'POST',
    body: JSON.stringify({ cohortId }),
  })) as { enrollment?: Enrollment }
  if (!body.enrollment) {
    throw new EnrollmentError('报名数据格式不对')
  }
  return body.enrollment
}
