// 测试夹具：合成假数据，字段形状照内容契约；不引用线上内容快照、真实站点或真实链接。
// 夹具源在 tests/fixtures/sample-content/，与 tests/fixtures/content/（内容同步快照）分开。
import courses from '../../../../tests/fixtures/sample-content/course/lite-courses.json'
import cohorts from '../../../../tests/fixtures/sample-content/learn/cohorts.json'
import examples from '../../../../tests/fixtures/sample-content/course/examples.json'
import lessons from '../../../../tests/fixtures/sample-content/course/lessons.json'
import tasks from '../../../../tests/fixtures/sample-content/crowd/tasks.json'
import { setContentForTest } from '../services/content'
import type { Content } from '../services/content'
import type { Course } from '../models/course'
import type { Cohort } from '../models/cohort'
import type { Example } from '../models/example'
import type { Lesson } from '../models/lesson'
import type { Task } from '../models/task'

export const testContent: Content = {
  version: 1,
  courses: courses as unknown as Course[],
  cohorts: cohorts as unknown as Cohort[],
  examples: examples as unknown as Example[],
  lessons: lessons as unknown as Lesson[],
  tasks: tasks as unknown as Task[],
}

/** 装载夹具内容（每个用例渲染前调用） */
export function installContent(): void {
  setContentForTest(testContent)
}
