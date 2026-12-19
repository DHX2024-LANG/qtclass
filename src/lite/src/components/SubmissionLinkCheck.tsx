import { useState } from 'react'

type Kind = 'Issue' | 'PR'

// 任务数据暂时没有交付物类型字段。只匹配这四项，不从任务文案猜测。
function expectedKind(slug: string): Kind | null {
  switch (slug) {
    case 'proposal-qtclass-site':
    case 'proposal-qtclass-lite':
      return 'Issue'
    case 'contribution-qtclass-site':
    case 'contribution-qtclass-lite':
      return 'PR'
    default:
      return null
  }
}

function checkLink(value: string, expected: Kind) {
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

function SubmissionLinkCheck({ slug }: { slug: string }) {
  const [value, setValue] = useState('')
  const kind = expectedKind(slug)
  if (!kind) return null

  const scope = slug.endsWith('-site') ? 'Site' : 'Lite'
  const result = value.trim() ? checkLink(value.trim(), kind) : null
  const link = result?.link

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
          onChange={(event) => setValue(event.target.value)}
          aria-invalid={!!result?.error}
          aria-describedby="linkCheckResult"
        />
      </label>
      <div id="linkCheckResult" role="status">
        {result?.error || (link
          ? `链接格式正确。请确认这条 ${kind} 对应的是 ${scope} 任务。`
          : '只在本页检查，不会提交作业。')}
      </div>
      {link && <CopyLink key={link} link={link} />}
    </div>
  )
}

function CopyLink({ link }: { link: string }) {
  const [notice, setNotice] = useState('')

  async function copyLink() {
    try {
      await navigator.clipboard.writeText(link)
      setNotice('已复制，请粘贴到作业表单。')
    } catch {
      setNotice('请手动复制上方的链接。')
    }
  }

  return (
    <div className="submissionCopy">
      <code>{link}</code>
      <button type="button" onClick={copyLink}>复制链接</button>
      <span role="status">{notice}</span>
    </div>
  )
}

export default SubmissionLinkCheck
