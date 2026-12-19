# 维护指南 — qtclass

面向在本仓改代码、发版本的人（含 AI）。项目介绍见 [README.md](./README.md)，组件路线图见各 `src/*/ROADMAP.md`。

## 目录

| 路径 | 内容 |
|------|------|
| `src/site/` | 课堂 Site（对外介绍站） |
| `src/lite/` | 课堂 Lite（学员端，微信式外壳） |
| `src/studio/` | 课堂 Studio（导师/管理端，Flutter） |
| `src/provider/` | 内容与身份门面（Go，FC 部署） |
| `manifests/terraform/` | 网关后端的 FC 与镜像配置 |
| `tests/` | 集成验证脚本 |

**内容数据的归属**：课程与课时（含展示与编排投影）归课程云 `qtcloud-course`；众包任务定义归 `qtcloud-crowd`（qtclass-provider 拉取 `published` 任务，失败时回退侧车）；qtclass 侧车只留 OSS 桶 `qtclass-provider` 的 `course/examples.json`、`learn/cohorts.json`（班级展示投影）与 `crowd/tasks.json`（兜底），由 provider 运行时读取、经 `GET /content` 下发（带 `version`，60 秒缓存）。`src/lite/` 只留壳——页面、路由、样式、文案；不在 lite 里新增课程内容数据文件。改内容 = `ossutil cp -r tests/fixtures/content/ oss://qtclass-provider/ --force`（对象键与本地目录同构，最多 60 秒生效），不改代码不发版；仓内 `tests/fixtures/content/` 是内容同步快照（同分组），内容大改后从 OSS 拉一份刷新。

## 测试

三档，改动落在哪一档就跑到哪一档：

1. **单元/组件测试**：`cd src/lite && npm test`（vitest + Testing Library）、`cd src/studio && flutter test`、`cd src/provider && go test ./...`。
   **测试不用真实数据**：夹具一律用合成数据（`tests/fixtures/sample-content/` 或测试内联），字段形状照内容契约，不拿线上内容快照、真实站点或真实链接当夹具；`tests/fixtures/content/` 是内容同步快照，测试不读它。lite 端验的是「provider 载荷形状 → lite 渲染」整条链路。
2. **集成验证**：`./tests/provider-lite-e2e.sh`（可选 `PORT` / `LITE_PORT` 改端口，`--keep-tmp` 留日志与截图）。
   一条命令走完：构建并启动 provider → 校验 `/content`（version、五类集合）、跨域预检（204 + 回显 Origin + 允许 Authorization）→ 以该 provider 为内容源构建 lite → 断言产物不含课程数据 → 无头浏览器渲染课堂页与课程主页，确认出现 provider 给的课程名与课时标题。
   **断言取 `/content` 实际返回值**，不写死条数；e2e 内容源用 `tests/fixtures/sample-content/`。改 provider 端点、改 lite 取数、改 `version` 时必跑。
3. **界面走查**：`./tests/run-tests.sh`（studio 桌面端，需图形环境）。

## 提交与发布

- 提交信息用 Conventional Commits：`feat(provider): …`、`fix(lite): …`、`docs: …`。
- 版本记录在各组件 CHANGELOG（`src/site/`、`src/lite/`、`src/studio/`、`src/provider/`），根 `CHANGELOG.md` 只在跨组件变更时记一笔。
- 发版三处同笔：`package.json`（或 Go 侧对应文件）+ 组件 CHANGELOG 定版 + tag；lite 用 `lite/vX.Y.Z`，provider 用 `provider/vX.Y.Z`。版本号由用户定。
- 每个 tag 必须建 GitHub Release（标题 = tag 名，正文取该版本 CHANGELOG 段；预发布勾 Pre-release）。只有 tag 没有 Release 算没发完。
- lite 的 CHANGELOG 历史上出现过重复的 `## [Unreleased]` 锚点，定版时锚定文件开头的 `# CHANGELOG\n\n## [Unreleased]`。
- lite 部署注入的环境变量：`VITE_QTCLOUD_AUTH_BASE_URL`（repo var `QTCLOUD_AUTH_BASE_URL`）、`VITE_QTCLASS_API_BASE_URL`（repo var `QTCLASS_API_BASE_URL`）。缺后者会让线上壳找不到内容源。
- 网关路由手工配并记录：`api.quanttide.com` 的路由由 `categories/quanttide-platform/scripts/api-gateway/deploy.sh` 维护，新增 provider 端点后要补一行并重跑该脚本。
