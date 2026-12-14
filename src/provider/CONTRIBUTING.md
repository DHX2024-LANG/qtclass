# CONTRIBUTING

qtclass-provider 的目录约定、改动流程与发版口径。项目介绍与接口表见 [README.md](./README.md)，施工顺序见 [ROADMAP.md](./ROADMAP.md)。

## 目录职责

| 路径 | 放什么 |
|------|--------|
| `cmd/server/` | 进程入口与路由组装（`buildRouter`）；新增端点在这里挂一行 |
| `internal/config/` | 环境变量集中读取与派生（`AuthBase`），别处不直接读 `os.Getenv` |
| `internal/content/` | 内容读取与装配：`Source` 接口（`Courses` / `Cohorts` / `Content`）与两个实现，内容文件键表 `fileKeys` |
| `internal/handler/` | HTTP 处理器：内容下发、身份转发、报名与报名列表；不存数据、不读盘 |
| `internal/middleware/` | 跨域等横切处理 |
| `internal/store/` | 报名存储：`Store` 接口与 `file` / `oss` 两驱动 |
| `docs/dev-guide/` | 设计取舍留档（存储分组、账号与支付），一次决策一篇，带日期 |
| `../../tests/fixtures/content/` | 内容同步快照，与 OSS 同键同分组；不进镜像、不被服务读取，测试不读它 |
| `../../tests/fixtures/sample-content/` | 合成测试夹具，与契约同构；单测与 e2e 使用，不含线上内容 |

## 内容数据

内容不进二进制。事实源在 OSS 桶 `qtclass-provider` 的 `content/` 下，按云分组 `course/ learn/ crowd/`（`auth/` 本仓无对象）；provider 每次请求读、60 秒缓存。

- **改内容**：改 OSS 对象，不发版。仓内快照同步刷新（`ossutil cp` 反向拉一份或从上游拷），保证本地快照与线上对齐；测试与 e2e 用合成夹具 `tests/fixtures/sample-content/`，不读内容快照。
- **不新增内容数据文件**：文件名即键名，新增一类内容要同时改 `internal/content/source.go` 的 `fileKeys`、OSS 对象、仓内快照与 `Assemble` 的载荷字段——这是一次契约变更，不是加一个文件。
- **不把内容塞回二进制**：没有 `go:embed`，也不再恢复。二进制里带内容等于「改一个字要发一次版」，这是 v0.2.0 明确去掉的。

## 加或改端点

1. 处理器写在 `internal/handler/`，只依赖注入进来的 `content.Source` / `store.Store` / 身份客户端；错误信息用固定英文串，前端按串判义。
2. 在 `cmd/server/buildRouter` 挂路由，方法写进 pattern（`GET /x`）。
3. 同步 `README.md` 的接口表，并在 `CHANGELOG.md` 记一笔；改了载荷结构或 `version` 要单独说明。
4. 网关路由手工配并记录：新增端点后要补一行并重跑网关脚本，否则外网不可达。
5. 补测试：新增端点至少覆盖未登录、无效入参与正常路径；错误码要与下面口径一致。

### 错误码口径

| 情形 | 状态 | `error` |
|------|------|---------|
| 未带或无效令牌 | 401 | `authorization required` / 身份云原串 |
| 令牌已撤销 / 已过期 | 401 | `token_revoked` / `token_expired` |
| 身份云故障 | 502 | `auth upstream unavailable` |
| 班不在班级表 | 404 | `cohort not found` |
| 班存在但不在招 | 409 | `cohort not open for enrollment`（带实际 `status`） |
| 内容源读不到 | 503 | `content unavailable` |
| 存储读失败 | 500 | `enrollment list failed` / `enrollment counts failed` |

内容失联与存储失联都不许伪装成「没有数据」：前者 503，后者 500。

## 测试

```bash
go vet ./...
go test ./...
```

**测试不用真实数据**：夹具一律用合成数据（`tests/fixtures/sample-content/` 或测试内联），字段形状照契约，不拿线上内容快照、真实站点或真实链接当夹具。

集成验证在仓根跑 `./tests/provider-lite-e2e.sh`——起 provider、校验 `/content` 与跨域预检、以其为内容源构建 lite、无头浏览器验渲染。改端点、改 lite 取数、改 `version` 必跑。

## 提交与发版

- 提交信息用 Conventional Commits：`feat(provider): …`、`fix(provider): …`、`docs(provider): …`。
- **发版三处同笔，缺一不算发布**：
  1. `CHANGELOG.md` 定版——把 `## [x.y.z] - 日期` 按倒序加到最上面，写清变更面（破坏性变更单列）。
  2. 打 annotated tag `provider/vX.Y.Z`；预发布（alpha / beta）照打，号里带后缀。
  3. 建 GitHub Release，正文取该版本 CHANGELOG 段；预发布勾 Pre-release，正式版不勾。
- 版本号由用户定，AI 不自行决定号段与是否发布。
- 发布后从父仓更新子模块指针。
