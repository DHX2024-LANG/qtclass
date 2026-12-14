# qtclass 与课程云、学习云的关联设计

2026-12-14 重写。原《关联信息存储设计》写于双云聚合时期；provider 自 beta.1（2026-12-08，现行 0.2.2）改为仓内自持内容服务，旧文档描述的调用链已不存在。本篇保留仍然有效的设计目标，现状另立一节。

## 现状：自持内容，上游只有身份云

provider 是数据面与应用侧集成层，当前不调用课程云与学习云。

- 内容事实源在 OSS 桶 `qtclass-provider`，按云分组 `course/ learn/ crowd/`（`auth/` 预留、本仓无对象）；provider 运行时读、60 秒缓存，二进制不带内容，经 `GET /content` 一次下发。
- 身份唯一上游是 qtcloud-auth：`GET /me` 转发 `/userinfo`，写接口以 Bearer 认人。
- 唯一写入面是报名：`POST /enroll` 落桶内 `learn/enrollments/`，一条一对象。端点全表见 provider README。

课程云聚合与播放器端点（`/player-data`、`/courses/{id}/player`）、学习云代理与完成回写（`POST /progress`、`POST /proposals`、`POST /completions` 等）已在 beta.1 下线：学习云上游当时已断，内容随自持一并撤除。Studio 播放器改走本地资产兜底，进度与完成记录暂无服务端落点——用户指南所述“完成记录回写学习云”目前没有端点承接，回归后才成立。

## 设计目标：云回归后生效

职责切分不变：**课程云定义内容与标准，学习云只记账**。课程云持 Course / Lesson / Scene 三级树，Criterion 一等实体挂载到 Lesson / Scene（`criteria []string` 引用列表）；学习云持 Learner × Criterion → Completion，不设本地验收标准实体，完成记录的 `criterion_id` 直指课程域 Criterion.id。

唯一的关联是 ID 同源直连：`Completion.criterion_id` 指向课程云 `Criterion.id`，服务端派发后跨域不变；Lesson / Scene 的 `criteria` 列表指向本领域 Criterion，标准的定义面在课程云内部。

由此不需要任何注册、同步或映射表。已知代价：完成历史指向的内容对象可被课程侧编辑，旧记录仍指向同一 id，当时的判定文案不再归档；若未来需要“通过当时规则”的可追溯性，再引入版本化归档，不预先建设。

## 回归缝

ROADMAP 的云回归：内容迁回课程云、账本迁回学习云、任务模型对齐新契约。回归缝是客户端契约不变、应用侧零改动；仓内期间的纪律是仓内是缓存不是事实源，带出处、可重建，回灌以云为准。触发条件是云模型稳定且出现第二个消费者。

同日的设计记录：`src/provider/docs/dev-guide/content-api-2026-12-14.md`（课程与课时读写 API）、`src/provider/docs/dev-guide/course-model-integration-2026-12-14.md`（课程模型整合）。
