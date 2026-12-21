import { useState } from 'react'
import { submissionKindOf, type SubmissionKind } from '../models/task'

function checkLink(value: string, expected: SubmissionKind) {
  const match = /^https:\/\/github\.com\/([^/?#\s]+\/[^/?#\s]+)(\/[^?#\s]*)?(?:[?#]\S*)?$/i.exec(value)
  if (!match) return { error: '请粘贴完整的 GitHub 链接，以 https://github.com/ 开头。' }
  if (match[1].toLowerCase() !== 'quanttide/qtclass') {
    return { error: '这项任务需要 quanttide/qtclass 仓库的链接。' }
  }

  const item = /^\/(issues|pull)\/([1-9]\d*)\/?$/.exec(match[2] ?? '')
  if (!item) return { error: `请打开具体的 ${expected}，复制带编号的详情页链接。` }

  const actual = item[1] === 'pull' ? 'PR' : 'Issue'
  if (actual !== expected) {
    return { error: `你贴的是 ${actual} 链接，这项任务要交 ${expected} 链接。` }
  }
  return { link: `https://github.com/quanttide/qtclass/${item[1]}/${item[2]}` }
}

// 交付物链接核对：只在本地检查，不提交作业；哪些任务要交 Issue / PR 由任务模型给出
function SubmissionLinkCheck({ slug }: { slug: string }) {
  const [value, setValue] = useState('')
  const [notice, setNotice] = useState('')
  const kind = submissionKindOf(slug)
  if (!kind) return null

  const scope = slug.endsWith('-site') ? 'Site' : 'Lite'
  const result = value.trim() ? checkLink(value.trim(), kind) : null
  const link = result?.link
  const status =
    result?.error ??
    (link
      ? `链接格式正确。请确认这条 ${kind} 对应的是 ${scope} 任务。`
      : '只在本页检查，不会提交作业。')

  function update(next: string) {
    setValue(next)
    setNotice('')
  }

  async function copyLink(target: string) {
    try {
      await navigator.clipboard.writeText(target)
      setNotice('已复制，请粘贴到作业表单。')
    } catch {
      setNotice('请手动复制上方的链接。')
    }
  }

  return (
    <div className="submissionCheck">
      <label>
        核对 {kind} 链接（可选）
        <input
          type="url"
          autoComplete="off"
          spellCheck={false}
          placeholder="粘贴 GitHub 链接"
          value={value}
          onChange={(event) => update(event.target.value)}
          aria-invalid={!!result?.error}
          aria-describedby="linkCheckStatus"
        />
      </label>
      {/* 校验结果与复制提示共用一个状态区，避免读屏重复播报 */}
      <div id="linkCheckStatus" role="status">
        <span>{status}</span>
        {notice && <span>{notice}</span>}
      </div>
      {link && (
        <div className="submissionCopy">
          <code>{link}</code>
          <button type="button" onClick={() => copyLink(link)}>
            复制链接
          </button>
        </div>
      )}
    </div>
  )
}

export default SubmissionLinkCheck
