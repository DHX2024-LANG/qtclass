# tests

qtclass 仓的测试。按「验什么」分三层，越往下越慢、越接近真实：

| 位置 | 层 | 跑法 |
|------|----|------|
| `src/provider/**/*_test.go` | 单元 | `cd src/provider && go test ./...` |
| `src/lite/**/*.test.tsx` | 单元 / 组件 | `cd src/lite && npm test` |
| `tests/0*.sh` | 端到端（场景） | `./tests/run-e2e.sh` |

## 测试数据

测试与 e2e 一律使用合成夹具 `tests/fixtures/sample-content/`（字段形状照内容契约，不含线上内容、真实站点或真实链接）。`tests/fixtures/content/` 是内容同步快照，只用于对齐 OSS 与本地直读，测试不读它。

## 端到端场景

每个场景一个脚本，只验一件事的完整链路：真身份云 → 真 provider → 真落盘 → 真浏览器。场景之间有前后依赖，靠工作目录里的产物衔接，不靠内存。

```bash
./tests/run-e2e.sh                 # 全部场景
./tests/run-e2e.sh --list          # 看场景与依赖
./tests/run-e2e.sh --only 01,03    # 只跑指定场景（前置产物自己保证）
./tests/run-e2e.sh --keep          # 失败排查用：保留工作目录与在跑的栈
```

| 场景 | 验什么 | 依赖 | 产出（`$E2E_WORK` 下） |
|------|--------|------|------------------------|
| `01-register.sh` | 注册拿真 RS256 token → 用它取 `/userinfo` 得 `sub` → provider `/me` 认同一 token | 无 | `token`、`subject`、`username` |
| `02-content.sh` | 匿名可取内容；五类齐全且 `version=1`；预检放行 `Authorization` | 无 | `content.json`、`recruiting.json` |
| `03-enroll.sh` | 无凭据 401 / 假 token 401 且不落记录 / 真 token 201 / 重复报名 200 幂等 / 名单 / 未知班 404 / 非招生中 409 | `01`、`02` | store 里的记录 |
| `04-persist.sh` | 重启 provider 后名单不变（验的是落盘，不是内存） | `01`、`03` | — |
| `05-lite-click.sh` | 浏览器里点「报名这个班」→ 页面变「已报名」且 provider 真落了记录；未登录访客只给登录入口 | `01`、`02` | — |

依赖是**数据依赖**：`03` 要 `01` 的真 token 和 `02` 的招生中班级列表。单跑一个场景前先把它的前置跑过（或用 `--only 01,02,03`），缺前置会明确报「缺前置产物」而不是跑出奇怪结果。

依赖工具：`go`、`node`/`npm`、`openssl`、`curl`、`python3`；**身份云源码**（默认按单仓路径推断 `domains/quanttide-auth/apps/qtcloud-auth/src/provider`，可用 `QTCLOUD_AUTH_SRC` 指定）；浏览器场景需要 `google-chrome`/`chromium`，缺了跳过不算失败。

## 栈拓扑

```
lite（静态站 :18096）
   │  GET /content、POST /enroll（Bearer）
   ▼
provider（:18081）── 身份核对 ──► 本地网关（:18080）── /qtcloud-auth/* ──► 身份云（:18090, SQLite 内存）
   │
   └─ 报名记录落 $E2E_WORK/store/enrollments.json
```

端口默认 `18090`（身份云）、`18080`（本地网关）、`18081`（provider）、`18096`（lite 静态站），可用 `E2E_*_PORT` 覆盖。**端口被占用直接报错停下**，不会"就着"已有进程跑——否则断言会打到上次残留的进程上，结果看着是绿的，测的却不是刚构建的东西。

- `tools/gateway`：补线上云 API 网关那段 `/qtcloud-auth` 前缀映射。provider 的上游基址是 `<API_BASE>/qtcloud-auth`，少了这层，本地地址口径就跟线上不一致；它顺带处理 CORS 预检，不处理会被前端当成「没登录」。
- `tools/static`：给 lite 产物用的静态站（SPA 回退 `index.html`），不依赖 `node_modules` 里的 vite preview。
- `lib/stack.sh`：栈控（起停四层、端口检查、等待）；状态全落文件，所以 `04` 能在自己进程里重启 provider。
- `lib/assert.sh`：`pass`/`fail` 计数与状态码、响应体断言。

## 设计取舍

- **不桩替身份云**：注册场景要真签发 JWT、真回 `sub`，桩替不掉这两件事。身份云本地只要 `DB_SQLITE_DSN=:memory:` 和一把现生成的 RSA 私钥，没有外部依赖。
- **断言取实际返回值**：内容条数、班级 id 从 `/content` 现读，不写死。内容改了测试不用跟着改。
- **状态落文件**：每个场景是独立进程，token、pid、日志都在 `$E2E_WORK`，因此 `--only` 单跑也能读到上次的产物。
- **反例也断言**：401 不只查状态码，还查「没落记录」；未登录不只查文案，还查「没有报名按钮」。

## 历史脚本

以下属早期 studio（Flutter）界面验证，靠窗口截图比对，与现在的 provider / lite 链路无关，未清理：

- `run-tests.sh`、`find-position.sh`、`lib/common.sh`、`screenshots/`、`report.txt`
- `provider-lite-e2e.sh`：较早的集成脚本，验 provider 内容 → lite 壳渲染（不含身份与报名）。栈搭建已收进本目录。
