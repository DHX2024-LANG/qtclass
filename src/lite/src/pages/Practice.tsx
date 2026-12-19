import { Link } from 'react-router-dom'
import { allTasks, statusLabel, taskStatusOf } from '../models/task'
import { taskItemPath } from '../routes'

// 实践页 = 货架：只列具体任务。卡片与课堂页同构（sectionHead + learnGrid + learnCard），
// 无筛选、无类别、无两把尺标签——分类与方法归库存侧 qtcloud-crowd lite
function Practice() {
  const tasks = [...allTasks()].sort((a, b) => a.slug.localeCompare(b.slug))

  return (
    <main>
      <section className="courseSection" aria-labelledby="practice-title">
        <div className="sectionHead">
          <div>
            <p>Practice</p>
            <h2 id="practice-title">任务</h2>
          </div>
        </div>

        {tasks.length === 0 && <p className="todayHint">货架当前为空。</p>}

        <p className="practiceRewardHint">
          任务交付验收通过后，代金券发放到 <Link to="/mine/wallet">我的钱包</Link>。
        </p>

        <div className="learnGrid">
          {tasks.map((task) => (
            <Link
              key={task.slug}
              to={taskItemPath(task.slug)}
              className="learnCard"
              aria-label={`${task.title} 任务详情`}
            >
              <div className="courseTop">
                <h3>{task.title}</h3>
                <span className={`taskStatus ${taskStatusOf(task.slug)}`}>
                                  {statusLabel(taskStatusOf(task.slug))}
                                </span>
              </div>
              <p className="summary">{task.description}</p>
              <span className="courseHomeLink" aria-hidden="true">
                任务详情 ›
              </span>
            </Link>
          ))}
        </div>
      </section>
    </main>
  )
}

export default Practice
