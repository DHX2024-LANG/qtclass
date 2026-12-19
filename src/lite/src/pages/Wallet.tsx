import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { useAuth } from 'react-quanttide-auth'
import LoginDialog from '../components/LoginDialog'
import { ROUTE_PATHS } from '../routes'
import {
  PayError,
  formatMoney,
  getWallet,
  listTransactions,
  listVouchers,
  transactionTypeLabel,
  voucherStatusLabel,
  type Transaction,
  type Voucher,
  type Wallet as WalletData,
} from '../services/pay'

// 我的钱包：余额、代金券与消费流水。未登录给登录入口，登录后从 provider 读取。
function Wallet() {
  const { token } = useAuth()
  const [loginOpen, setLoginOpen] = useState(false)
  const [state, setState] = useState<{
    token: string
    wallet: WalletData | null
    vouchers: Voucher[]
    transactions: Transaction[]
    error: string | null
  } | null>(null)

  useEffect(() => {
    if (!token) return
    let alive = true
    const currentToken = token
    void Promise.all([getWallet(currentToken), listVouchers(currentToken), listTransactions(currentToken)])
      .then(([walletData, voucherList, txList]) => {
        if (!alive) return
        setState({
          token: currentToken,
          wallet: walletData,
          vouchers: voucherList,
          transactions: txList,
          error: null,
        })
      })
      .catch((err) => {
        if (!alive) return
        setState({
          token: currentToken,
          wallet: null,
          vouchers: [],
          transactions: [],
          error: err instanceof PayError ? err.message : '钱包加载失败，请稍后再试',
        })
      })
    return () => {
      alive = false
    }
  }, [token])

  const current = state && state.token === token ? state : null
  const wallet = current?.wallet ?? null
  const vouchers = current?.vouchers ?? []
  const transactions = current?.transactions ?? []
  const error = current?.error ?? null
  const loading = token !== null && current === null

  if (!token) {
    return (
      <main>
        <Link to={ROUTE_PATHS.mine} className="backLink">
          ← 我的
        </Link>
        <div className="mineCard">
          <p className="mineHint">登录后查看余额、代金券与消费记录</p>
          <button type="button" className="cohortEnrollButton" onClick={() => setLoginOpen(true)}>
            登录
          </button>
        </div>
        {loginOpen && <LoginDialog onClose={() => setLoginOpen(false)} />}
      </main>
    )
  }

  return (
    <main>
      <Link to={ROUTE_PATHS.mine} className="backLink">
        ← 我的
      </Link>

      {loading && <p className="mineHint">钱包加载中…</p>}
      {error && <p className="liteError">{error}</p>}

      <div className="mineCard walletBalanceCard">
        <p className="mineHint">可用余额</p>
        <strong className="walletBalance">{formatMoney(wallet?.balance)}</strong>
      </div>

      <div className="mineCard">
        <p className="mineHint">我的代金券（{vouchers.length} 张）</p>
        {vouchers.length === 0 ? (
          <p className="walletEmpty">暂无代金券。任务交付验收通过后，代金券会发放到这里。</p>
        ) : (
          <ul className="walletList">
            {vouchers.map((v) => (
              <li key={v.id} className="walletRow">
                <span>
                  <strong>{formatMoney(v.amount)}</strong>
                  <small>
                    {v.status === 'issued' ? `有效期至 ${v.expires_at.slice(0, 10)}` : voucherStatusLabel(v.status)}
                  </small>
                </span>
                <span className={`walletTag ${v.status}`}>{voucherStatusLabel(v.status)}</span>
              </li>
            ))}
          </ul>
        )}
      </div>

      <div className="mineCard">
        <p className="mineHint">消费流水</p>
        {transactions.length === 0 ? (
          <p className="walletEmpty">暂无流水</p>
        ) : (
          <ul className="walletList">
            {transactions.map((tx) => (
              <li key={tx.id} className="walletRow">
                <span>
                  <strong>{transactionTypeLabel(tx.type)}</strong>
                  <small>{tx.created_at.slice(0, 10)}</small>
                </span>
                <span className="walletAmount">{formatMoney(tx.amount)}</span>
              </li>
            ))}
          </ul>
        )}
      </div>
    </main>
  )
}

export default Wallet
