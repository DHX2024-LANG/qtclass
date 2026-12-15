# qtclass 与课程云、学习云的关联设计

2026-12-15 更新：课程内容已回灌课程云（provider `v0.3.0`）。原《关联信息存储设计》写于双云聚合时期，beta.1（2026-12-08）曾短暂改为应用侧自持内容，现内容实体重新依赖课程云 API。本篇保留仍然有效的设计目标，现状见下节。

## 现状：内容实体来自课程云 API，应用侧只留侧车

- **内容实体（Course / Lesson / Scene / Criterion）**：唯一事实源在课程云 OSS 桶 `qtcloud-course-provider`，由 qtcloud-course provider 经 API 提供（`<API_BASE>/qtcloud-course` 的 `/courses`、`/lessons`，以及场景/标准端点）。qtclass provider 通过 API 读取，**不直读课程云桶**；上游请求 5 秒超时、60 秒缓存、失败陈旧降级，从没成功过回 503。
- **应用侧侧车与报名**：OSS 桶 `qtclass-provider`，按云分组 `course/`（`course-meta.json` 展示/编排元数据、`lesson-display.json` 课时展示投影、`examples.json`）、`learn/`（`cohorts.json`、`enrollments/{班}/{sub}`）、`crowd/`（`tasks.json`）。provider 运行时聚合侧车与课程云实体，经 `GET /content`、`GET /courses`、`GET /cohorts` 下发；二进制不带内容数据。
- **身份唯一上游**是 qtcloud-auth：`GET /me` 转发 `/userinfo`，写接口以 Bearer 认人。
- **唯一写入面**是报名：`POST /enroll` 落桶内 `learn/enrollments/`，一条一对象。端点全表见 provider README。

课程云上的内容不等于课堂货架：qtclass provider 用侧车白名单过滤（课程 `course-meta.online=true`、课时必须存在 `lesson-display` 且 `status=published`），Studio `/courses` 看课程云全量。

播放器端点（`/player-data`、`/courses/{id}/player`）、学习云代理与完成回写（`POST /progress`、`POST /proposals`、`POST /completions` 等）在 beta.1 下线后尚未恢复；学习云生态仍待回归。Studio 播放器暂走本地资产兜底。

## 设计目标：学习云回归后生效

职责切分不变：**课程云定义内容与标准，学习云只记账**。课程云持 Course / Lesson / Scene 三级树，Criterion 一等实体挂载到 Lesson / Scene（`criteria []string` 引用列表）；学习云持 Learner × Criterion → Completion，不设本地验收标准实体，完成记录的 `criterion_id` 直指课程域 Criterion.id。

唯一的关联是 ID 同源直连：`Completion.criterion_id` 指向课程云 `Criterion.id`，服务端派发后跨域不变；Lesson / Scene 的 `criteria` 列表指向本领域 Criterion，标准的定义面在课程云内部。

由此不需要任何注册、同步或映射表。已知代价：完成历史指向的内容对象可被课程侧编辑，旧记录仍指向同一 id，当时的判定文案不再归档；若未来需要“通过当时规则”的可追溯性，再引入版本化归档，不预先建设。

## 回归缝

课程内容回归已于 2026-12-15 完成（客户端契约不变、应用侧零改动）；学习云账本与任务模型仍待回归。qtclass 侧文件是展示投影/应用数据，不是课程内容事实源，可重建；内容以课程云为准。

同日的设计记录：`src/provider/docs/dev-guide/content-api-2026-12-14.md`（课程与课时读写 API 设计稿，写入面主体归课程云，qtclass 不另起内容写 API）、`src/provider/docs/dev-guide/course-model-integration-2026-12-14.md`（课程模型整合）。
