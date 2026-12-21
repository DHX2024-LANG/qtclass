// 意见反馈（压入页）：写一段原话交给产品运营云。未登录先登录，登录窗与「我的」页共用。
import { useState, type FormEvent } from 'react'
import { Link } from 'react-router-dom'
import { useAuth } from 'react-quanttide-auth'
import LoginDialog from '../components/LoginDialog'
import { ROUTE_PATHS } from '../routes'
import { FEEDBACK_TAGS, FeedbackError, submitFeedback } from '../services/feedback'

function MineFeedback() {
  const { token } = useAuth()
  const [loginOpen, setLoginOpen] = useState(false)
  const [content, setContent] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [done, setDone] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    if (!token) {
      setLoginOpen(true)
      return
    }
    setSubmitting(true)
    setError(null)
    try {
      await submitFeedback(token, content, FEEDBACK_TAGS)
      setContent('')
      setDone(true)
    } catch (err) {
      setDone(false)
      setError(err instanceof FeedbackError ? err.message : '反馈没提交成功，请稍后再试')
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <main>
      <Link to={ROUTE_PATHS.mine} className="backLink">
        ← 我的
      </Link>

      {token ? (
        <form className="mineCard" onSubmit={submit} aria-label="提交意见反馈">
          <p className="mineHint">写你的原话：哪里卡住、哪里想不通，一句话也行。运营同学照原话整理。</p>
          <textarea
            className="field feedbackInput"
            aria-label="反馈内容"
            placeholder="写下你的反馈…"
            value={content}
            onChange={(event) => {
              setContent(event.target.value)
              setDone(false)
            }}
          />
          {error && <p className="liteError">{error}</p>}
          {done && <p className="liteNote">已提交，谢谢你的原话。</p>}
          <button className="primaryButton" type="submit" disabled={submitting || content.trim() === ''}>
            {submitting ? '提交中…' : '提交反馈'}
          </button>
        </form>
      ) : (
        <div className="mineCard">
          <p className="mineHint">登录后提交反馈：写你的原话，我们照原话整理。</p>
          <button type="button" className="primaryButton" onClick={() => setLoginOpen(true)}>
            登录后提交反馈
          </button>
        </div>
      )}

      {loginOpen && <LoginDialog onClose={() => setLoginOpen(false)} />}
    </main>
  )
}

export default MineFeedback
