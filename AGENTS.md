# AGENTS.md - qtclass

维护流程见 [CONTRIBUTING.md](./CONTRIBUTING.md)。

## 内容归属

- **课程云 OSS 是课程内容实体的唯一事实源**；qtclass 不直读课程云桶，而是通过 qtcloud-course API 读取（`<API_BASE>/qtcloud-course` 的 `/courses` `/lessons`）。应用侧侧车在 OSS 桶 `qtclass-provider`，按分组：`course/`（`course-meta.json` 展示/编排元数据、`lesson-display.json` 课时展示投影、`examples.json`）、`learn/`（cohorts、enrollments 报名）、`crowd/`（tasks）；provider 运行时聚合课程云 API 实体与侧车（60 秒缓存）并经 `GET /content` / `GET /courses` 下发（带 `version`）；二进制不带内容数据，`src/lite/` 只留壳，不在 lite 新增课程内容数据文件
- `tests/fixtures/content/` 是侧车内容同步快照，同样按 `course/ learn/ crowd/` 分组（用于 `ossutil` 上传 OSS 与本地目录直读，不进镜像、不被服务读取）；改侧车内容 = `ossutil cp -r tests/fixtures/content/ oss://qtclass-provider/ --force`（最多 60 秒生效），不改代码不发版；课程/课时正本改课程云；lite 页面文案、路由、样式归 lite
- 新增 provider 端点后，记得在 `categories/quanttide-platform/scripts/api-gateway/deploy.sh` 补路由（网关手工配并记录）

## 测试

- 单测：`cd src/lite && npm test`、`cd src/studio && flutter test`、`cd src/provider && go test ./...`
- 集成：`./tests/provider-lite-e2e.sh`——起 provider、校验 `/content` 与跨域预检、以其为内容源构建 lite、无头浏览器验渲染；改了 provider 端点、lite 取数或 `version` 必跑
- **测试不用真实数据**：夹具一律用合成数据（`tests/fixtures/sample-content/` 或测试内联），字段形状照内容契约，不拿线上内容快照、真实站点或真实链接当夹具；`tests/fixtures/content/` 只作内容同步快照，测试不读它
- 集成脚本断言取 `/content` 实际返回值，不写死条数；e2e 内容源同样用 `tests/fixtures/sample-content/`

## 版本发布

### 标签命名

| 范围 | 格式 | 示例 |
|------|------|------|
| 仓库级 | `vX.Y.Z` | `v0.0.2` |
| 子包 | `<子包>/vX.Y.Z` | `studio/v0.0.2` |

### CHANGELOG

- 根 `CHANGELOG.md` 只记仓库级大变更，一行一条，不列细节
- 子包版本见各自 `CHANGELOG.md`（如 `src/studio/CHANGELOG.md`）
- v0.x 阶段根 CHANGELOG 从简，v1.0.0+ 后再充实

### GitHub Release

- **每个 tag 必须有对应的 GitHub Release**，标题即 tag 名，正文取该版本 CHANGELOG 段
- 预发布（alpha / beta / rc）勾 Pre-release，正式版不勾
- tag 与 Release 同一轮推送完成；只有 tag 没有 Release 视为发布未做完
