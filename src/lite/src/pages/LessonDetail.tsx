import { Link, useParams } from 'react-router-dom'
import { LessonContentView } from 'react-quanttide-course'
import { getLesson, publishedLessonsOf } from '../models/lesson'
import { lessonPath, ROUTE_PATHS } from '../routes'

// 课时详情：课时内容与验收渲染由 react-quanttide-course 的 LessonContentView 统一承载，
// 本页只保留课堂侧的阶段/提示/课时导航。
function LessonDetail() {
  const { name } = useParams()
  const lesson = name ? getLesson(name) : undefined

  if (!lesson) {
    return (
      <main>
        <div className="liteNotFound">
          <h2>课时未找到</h2>
          <Link to={ROUTE_PATHS.classroom} className="liteLink">
            返回课堂
          </Link>
        </div>
      </main>
    )
  }

  const siblings = publishedLessonsOf(lesson.course)
  const index = siblings.findIndex((item) => item.name === lesson.name)
  const prev = index > 0 ? siblings[index - 1] : undefined
  const next = index >= 0 && index < siblings.length - 1 ? siblings[index + 1] : undefined

  return (
    <main>
      {(lesson.phase || lesson.kicker || lesson.lede) && (
        <header className="lessonHero">
          {lesson.phase && <p className="lessonPhase">{lesson.phase}</p>}
          {lesson.kicker && <span className="lessonKicker">{lesson.kicker}</span>}
          {lesson.lede && <p>{lesson.lede}</p>}
        </header>
      )}

      <LessonContentView
        lesson={lesson.content}
        scenes={lesson.scenes}
        criteria={lesson.criteria}
      />

      <article className="taskBody">
        {lesson.tip && <p className="lessonCallout">{lesson.tip}</p>}
        {lesson.foot && <p className="lessonFoot">{lesson.foot}</p>}
        {(prev || next) && (
          <nav className="lessonNav" aria-label="课时导航">
            <div>
              {prev && (
                <Link to={lessonPath(prev.name)} className="lessonNavLink">
                  <span className="lessonNavDir">‹ 上一课</span>
                  <span className="lessonNavTitle">{prev.content.title}</span>
                </Link>
              )}
            </div>
            <div className="lessonNavNext">
              {next && (
                <Link to={lessonPath(next.name)} className="lessonNavLink">
                  <span className="lessonNavDir">下一课 ›</span>
                  <span className="lessonNavTitle">{next.content.title}</span>
                </Link>
              )}
            </div>
          </nav>
        )}
        <p className="submitHint">课时内容与教程仓同源，改动以教程仓为准。</p>
      </article>
    </main>
  )
}

export default LessonDetail
