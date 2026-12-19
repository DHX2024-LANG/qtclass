# AGENTS.md - provider

维护流程见 [CONTRIBUTING.md](./CONTRIBUTING.md)，接口与环境变量见 [README.md](./README.md)。

## 硬约束

- **内容不进二进制**。没有 `go:embed`；**课程/课时内容实体来自课程云 API**（`<API_BASE>/qtcloud-course`；唯一事实源在课程云 OSS，qtclass 不直读课程云桶）。众包任务定义以 qtcloud-crowd 的 `published` 任务为主源（`<API_BASE>/qtcloud-crowd/api/tasks?status=published`），失败时回退侧车 `crowd/tasks.json`；应用侧侧车在 OSS 桶 `qtclass-provider`（`course/examples.json`、`learn/cohorts.json`、`crowd/tasks.json`）。内容、上架状态（`Course.online` / `Lesson.status`）与展示投影都走课程云；班级状态/字段走管理员接口 `PUT /admin/cohorts/{id}`（写回后刷新缓存）。
- **仓内 `tests/fixtures/content/` 是侧车内容同步快照，不是事实源**。改了它不等于改了线上；改了线上要顺手把快照拉回来对齐。
- **测试不用真实数据**：夹具一律用合成数据（`tests/fixtures/sample-content/` 或测试内联），字段形状照契约，不拿线上内容快照、真实站点或真实链接当夹具；`tests/fixtures/content/` 不供测试读取。
- **别在 provider 里改 lite 的文案、路由、样式**，也别在 lite 里加课程内容数据文件——lite 只留壳。
- **版本号由用户定**。不自行决定号段、不自行发布；预发布也要推 tag。

## 常见改动的连带清单

| 改什么 | 还要一起改 |
|--------|-----------|
| 加/改端点 | `internal/handler/` → `cmd/server/buildRouter` → README 接口表 → 网关路由 → CHANGELOG → 测试 |
| 载荷结构或 `version` | `internal/content/content.go` 的 `Assemble` → lite 侧解析 → e2e 断言 → CHANGELOG |
| 内容文件键 | `internal/content/source.go` 的 `fileKeys` → OSS 对象 → 仓内快照 → README 数据出处 |
| 课程云实体字段 | toolkit `packages/go/pkg` → 课程云 provider 契约 → 本仓 `internal/content/cloud.go` → 测试夹具 `cloud/` |
| 测试夹具 | `tests/fixtures/sample-content/` 与契约同构，测试不读 `tests/fixtures/content/` 内容快照 |

## 发版

三处同笔，缺一不算发布：CHANGELOG 定版 → annotated tag `provider/vX.Y.Z` → GitHub Release（正文取 CHANGELOG 段，预发布勾 Pre-release）。发完从父仓更新子模块指针。

## 操作经验

- **内容源与学习云是两条线**：内容读不到回 503，学习云读写失败回 503/500，别混成一种错。班不存在是 404，班不在招是 409，状态回退/跳级是 409——几种错不许互相顶替。
- **本地起服务**用 `QTCLASS_CONTENT_DIR` 指目录（免凭证、改文件立即生效）；生产不设它。
- **提交前跑**：`go vet ./...`、`go test ./...`；动了端点或取数再跑仓根 `./tests/provider-lite-e2e.sh`。
- **Dockerfile 与镜像**：多阶段构建，镜像只带二进制，不带内容数据；`GOPRIVATE` 是给自有 toolkit module 走的，别删。
