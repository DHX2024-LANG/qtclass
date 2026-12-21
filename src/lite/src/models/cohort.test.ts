import { describe, it, expect } from 'vitest'
import { pickFeaturedCohort } from './cohort'
import type { Cohort } from './cohort'

function cohort(id: string, status: Cohort['status']): Cohort {
  return { id, course: 'demo-code', name: id, status }
}

describe('pickFeaturedCohort：课堂卡片展示哪一期', () => {
  it('没有班级时返回 undefined', () => {
    expect(pickFeaturedCohort([])).toBeUndefined()
  })

  it('只有一期时就是那一期', () => {
    expect(pickFeaturedCohort([cohort('a', 'running')])?.id).toBe('a')
  })

  it('已报名且未结课的班级优先于招生中，即使排在后面', () => {
    const list = [cohort('recruiting', 'recruiting'), cohort('mine', 'running')]
    expect(pickFeaturedCohort(list, ['mine'])?.id).toBe('mine')
  })

  it('招生中优先于进行中、已结课', () => {
    const list = [cohort('closed', 'closed'), cohort('running', 'running'), cohort('open', 'recruiting')]
    expect(pickFeaturedCohort(list)?.id).toBe('open')
  })

  it('进行中优先于已结课', () => {
    const list = [cohort('closed', 'closed'), cohort('running', 'running')]
    expect(pickFeaturedCohort(list)?.id).toBe('running')
  })

  it('调换不同优先级班级的顺序，结果一致', () => {
    const a = [cohort('closed', 'closed'), cohort('open', 'recruiting'), cohort('running', 'running')]
    const b = [...a].reverse()
    expect(pickFeaturedCohort(a)?.id).toBe('open')
    expect(pickFeaturedCohort(b)?.id).toBe('open')
  })

  it('同优先级沿用接口顺序', () => {
    const list = [cohort('first', 'recruiting'), cohort('second', 'recruiting')]
    expect(pickFeaturedCohort(list)?.id).toBe('first')
  })

  it('已报名但已结课的班级不享受最高优先级', () => {
    const list = [cohort('old', 'closed'), cohort('open', 'recruiting')]
    expect(pickFeaturedCohort(list, ['old'])?.id).toBe('open')
  })

  it('全部结课时仍显示一期，且是接口里的第一个', () => {
    const list = [cohort('c1', 'closed'), cohort('c2', 'closed')]
    expect(pickFeaturedCohort(list)?.id).toBe('c1')
  })
})
