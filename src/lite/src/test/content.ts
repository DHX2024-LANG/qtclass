// 测试夹具：合成假数据，字段形状照 /content 契约（version 2）；班级与任务进度属学习云快照。
// 内容实体示例在 tests/fixtures/sample-content/cloud/，侧车在 course/ learn/ crowd/；
// 这里只放 Lite 消费用的合成载荷。
import courses from './fixtures/lite-courses.json'
import cohorts from '../../../../tests/fixtures/sample-content/learn/cohorts.json'
import examples from '../../../../tests/fixtures/sample-content/course/examples.json'
import lessons from './fixtures/lessons.json'
import rawTasks from '../../../../tests/fixtures/sample-content/crowd/tasks.json'
import { setContentForTest } from '../services/content'
import type { Content } from '../services/content'
import type { ClassroomCourse as Course } from 'quanttide-course'
import type { Cohort } from '../models/cohort'
import type { Example } from '../models/example'
import type { ClassroomLesson as Lesson } from 'quanttide-course'
import type { Task, TaskStatus } from '../models/task'

type RawTask = Task & { status: TaskStatus }

function toTask(raw: RawTask): Task {
  const task: RawTask = { ...raw }
  delete (task as Partial<RawTask>).status
  return task
}

export const testContent: Content = {
  version: 2,
  courses: courses as unknown as Course[],
  cohorts: cohorts as unknown as Cohort[],
  examples: examples as unknown as Example[],
  lessons: lessons as unknown as Lesson[],
  tasks: (rawTasks as unknown as RawTask[]).map(toTask),
  taskProgress: (rawTasks as unknown as RawTask[]).map((task) => ({
    taskSlug: task.slug,
    status: task.status,
  })),
}

/** 装载夹具内容（每个用例渲染前调用） */
export function installContent(): void {
  setContentForTest(testContent)
}
