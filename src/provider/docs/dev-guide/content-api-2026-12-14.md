# 课程与课时读写 API 设计

# 课程与课时读写 API 设计

> 2026-12-15 更新：内容实体唯一事实源在课程云 OSS，读写 API 已由 qtcloud-course provider 提供（写入面鉴权 qtcloud-auth + ETag 护栏 + 外键校验，`provider/v0.2.0`）。qtclass 不另起内容写 API，本篇仅作历史设计稿保留。

2026-12-14 设计稿（未实现）：给课程与课时开一条带鉴权的读写通道，替代“只能 ossutil 传桶”的单行维护方式。权限看身份云角色，不看路径——路径不设 `/admin` 前缀。

## 意图（一句话）

内容维护从“改文件传桶”升级为“调 API 读写”，但事实源不变：API 写的仍是 OSS 同一批对象，改内容依旧不改代码、不发版。

## 路径与权限

路径即 `internal/content/source.go` 的 `fileKeys` 键名，看到路径就知道写的是哪个对象。列表一律走既有 `GET /content`（一次拿全），新端点只做单条读写。

| 方法 | 路径 | 权限 | 事实源对象 |
|:-----|:-----|:-----|:-----------|
| GET | `/courses/{id}` | 公开 | `course/courses.json`（Studio 目录） |
| PUT | `/courses/{id}` | admin | 同上 |
| GET | `/lite-courses/{slug}` | 公开 | `course/lite-courses.json`（Lite 课程卡） |
| PUT | `/lite-courses/{slug}` | admin | 同上 |
| GET | `/lessons/{name}` | 公开 | `course/lessons.json`（课时正文） |
| PUT | `/lessons/{name}` | admin | 同上 |

读为公开与现状一致：draft 课时本来就随 `GET /content` 整份下发，Lite 客户端自行过滤，本次不改这个口径。写需 `Bearer` token 经 qtcloud-auth 核对，`role=admin` 才放行，否则 401（无票）/ 403（非管理员）；管理员判定复用 `handler/me.go` 的 `isAdmin`，本服务不维护管理员名单。

## 读写语义

**PUT 即新建或整体替换**：路径键与 body 键不一致回 400；键已存在回 200，新建回 201，响应体为实体本身并带 `ETag`。

**ETag 是可选护栏**：`GET` 返回的 `ETag` 是背后整份文件的哈希，`PUT` 带上则过期回 412，不带则直接覆盖——与现状 `ossutil cp --force` 同口径，桶已开版本控制，误写可回滚。跨实例的并发写靠它兜底，单实例内读改写持锁。

**写前直读最新**：合并基于绕过 60 秒缓存的最新文件，不基于陈旧缓存合并；写成功即失效本实例该键缓存——写的人立刻看到，其他实例最多 60 秒。校验不过一个字节都不写，不给半份状态。

## 校验

写入面从严，宁可 400 也不让笔误静默上线。请求体必须是 JSON 对象，超 256 KiB 回 413（`MaxBytesReader`）。

课时的 `status` 只认 `draft` / `published`；`course` 必须已存在于 Lite 课程卡的 `name`，否则 400 `unknown course`。`steps[].blocks[].kind` 只认 `note` `copy` `code` `link` `image` 五种，未知 kind 直接拒绝——新块类型是一次契约变更，先改 Lite 再放开白名单，不让它落到线上靠 Lite 降级兜底。

课程卡的 `slug` 须匹配 `^[a-z0-9-]+$`；改 `name` 时若已有课时引用旧名回 409，先迁课时再改名。引用完整性在写入时守住，不留给展示端。Studio 课程的 `id` 与 `stages[].lessons[].id` 文件内唯一，`stages` 必填。

## 落地改动清单

- `internal/content/`：新增写接口（`Put` 加失效缓存），dir / oss 两驱动实现，oss 驱动写前直读、写后失效；
- `internal/handler/`：新写处理器，走鉴权、校验、读改写、`ETag` 五步；
- `cmd/server/buildRouter`：挂六条路由；
- 网关：`categories/quanttide-platform/scripts/api-gateway/deploy.sh` 补路由，手工配并记录；
- 文档：README 接口表、`docs/api-references/provider.md`、根 CHANGELOG；
- 测试：单测覆盖校验、权限、412，e2e 加“写→读回环”，内容源指向 fixtures 的临时拷贝目录，不污染仓内快照。

## 非目标

不做 DELETE：下线用 `online: false` / `status: draft`，物理删除走 OSS 控制台，版本控制可回滚。不做 PATCH：整体替换即可，编辑器先 GET 再 PUT。不做批量导入：整批仍走 `ossutil cp -r`。

不动 `/content` 的 `version`：载荷形状没变，Lite 无感。不碰 `learn/` `crowd/` 组：班级、任务、示例同模式可扩展，v1 只开课程与课时三份文件。

## 生效与快照

API 写 OSS 后的生效口径与 ossutil 完全一致：本实例立即、其他实例最多 60 秒、不发版。仓内内容同步快照 `tests/fixtures/content/` 不被 API 触碰——线上改完仍要回拉快照，保证本地快照与线上对齐；测试与 e2e 改用合成夹具 `tests/fixtures/sample-content/`，不再依赖这份快照。

本地以 `QTCLASS_CONTENT_DIR` 起服务时写落本地目录：指快照目录就等于直接改快照，改完再传 OSS，本地开发闭环照旧。

## 待定

既有 `GET /admin/enrollments` 要不要一并去掉 `/admin` 前缀：属破坏性变更，另开一篇决策。限流与防滥用放网关层，本服务不重复做。
