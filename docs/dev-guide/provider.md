# qtclass 与课程云、学习云的关联设计

2026-12-15 更新，两件根本变化：

- 课程内容已回灌课程云（provider `v0.3.0`）：课程云 OSS 是内容实体唯一事实源，qtcloud-course 经 API 提供给 qtclass。
- 学习云设计已根本改变：**学习云管理的是班级与学习成果**（学员作品），旧 `Learner × Criterion → Completion` 记账模型不再成立。参考 [量潮学习云 · 学员作品合集](https://lite.learn.cloud.quanttide.com/)。

## 现状

### 课程云：内容实体唯一事实源（已依赖）

- **内容实体（Course / Lesson / Scene / Criterion）**：唯一事实源在课程云 OSS 桶 `qtcloud-course-provider`，由 qtcloud-course provider 经 API 提供（`<API_BASE>/qtcloud-course` 的 `/courses`、`/lessons`，以及场景/标准端点）。qtclass provider 通过 API 读取，**不直读课程云桶**；上游请求 5 秒超时、60 秒缓存、失败陈旧降级，从没成功过回 503。
- **应用侧侧车与报名**：OSS 桶 `qtclass-provider`，按云分组 `course/`（`course-meta.json` 展示/编排元数据、`lesson-display.json` 课时展示投影、`examples.json`）、`learn/`（`cohorts.json`、`enrollments/{班}/{sub}`）、`crowd/`（`tasks.json`）。provider 运行时聚合侧车与课程云实体，经 `GET /content`、`GET /courses`、`GET /cohorts` 下发；二进制不带内容数据。
- 课程云上的内容不等于课堂货架：qtclass provider 用侧车白名单过滤（课程 `course-meta.online=true`、课时必须存在 `lesson-display` 且 `status=published`），Studio `/courses` 看课程云全量。

### 学习云：管理班级与学习成果（方向已定，qtclass 尚未接入 API）

- **设计口径**：学习云管理**班级**与**学习成果**。班级是学员归属（如 AI编程班 / AI创意班）；学习成果是学员的真实产出与配套材料。参考 [学员作品合集](https://lite.learn.cloud.quanttide.com/)：按班级、学员两个维度筛选；成果卡包含标题、说明、状态（已完成 / 进行中 / 已同步 / 已收录 / 已封版 / 配套材料）、所属班级、链接与动作文案。
- **旧设计已废止**：学习云不再是「只记账」的 `Learner × Criterion → Completion` 模型。课程云仍持有 `Criterion`（课程内容与验收标准），但学习云不再承接 `criterion_id` 完成记录，也不以完成回写作为课堂与学习云的关联方式。
- **学习云现有实现进度**：qtcloud-learn provider 当前有 `/learners`、`/schedules`、`/tasks`、`/completions`、`/artifacts`（产出物读取预留，回空列表）；`artifacts` 字段对齐 lite 作品卡（`title` / `note` / `state` / `url` / `action` + `learner_id`）。lite 当前数据为仓内静态 `learners.ts`（契约静态先行），provider 接通后换数据源、页面不动。**班级与学习成果的正式 API 契约以学习云仓为准，qtclass 不先自造。**
- **qtclass 侧现状**：班级展示与招生仍由侧车 `learn/cohorts.json`（招生状态、限额、报名窗口、报名入口）与 `learn/enrollments/{班}/{sub}`（报名记录）承载。这是**招生/报名（应用侧）数据**，不等于学习云的班级与学习成果事实源。接入学习云后，班级与学习成果事实源归学习云，qtclass provider 经 `<API_BASE>/qtcloud-learn` 聚合/转发，侧车只留招生与展示投影。

### 身份与写入面

- **身份唯一上游**是 qtcloud-auth：`GET /me` 转发 `/userinfo`，写接口以 Bearer 认人。
- **唯一写入面**是报名：`POST /enroll` 落桶内 `learn/enrollments/`，一条一对象。端点全表见 provider README。

### 尚未恢复

播放器端点（`/player-data`、`/courses/{id}/player` 等）在 beta.1 下线后尚未恢复，Studio 播放器暂走本地资产兜底；学习云代理不按旧完成记录/立项模型恢复，改为按新学习云「班级 + 学习成果」契约接入。

## 设计目标：学习云接入后生效

职责三分：

- **课程云**：定义课程内容与标准——Course / Lesson / Scene 三级树，Criterion 一等实体挂载到 Lesson / Scene（`criteria []string` 引用列表）。
- **学习云**：管理班级与学习成果——学员归属哪个班级、产出了哪些成果（作品与配套材料）及其状态。
- **qtclass**：应用侧集成层，面向 Studio / Lite / Site 聚合课程云内容、学习云班级与成果、自身招生与展示数据；客户端单依赖不变。

关联方式仍不建同步表或映射表：

- 身份用 qtcloud-auth `sub` 同源直连；
- 课程用课程键（slug，如 `vibe-coding`）；
- 班级与学习成果由学习云契约携带与学员、课程的关联（具体字段以学习云 API 定稿为准）；qtclass 侧只保留招生语义与展示投影。

## 回归缝

- **课程内容**：回归已于 2026-12-15 完成（`provider/v0.3.0` + `lite/v0.5.9` + `studio/v0.2.4`），客户端契约不变、应用侧零改动；qtclass 侧文件是展示投影/应用数据，不是课程内容事实源，可重建，内容以课程云为准。
- **学习云**：按新设计接入班级与学习成果（`<API_BASE>/qtcloud-learn`）；旧 Completion / `criterion_id` 记账与 `POST /completions` 关联不复活。接入前 qtclass 的 `learn/cohorts.json` 与 `learn/enrollments/` 保持现状，接入后侧车降为招生与展示投影。

同日的设计记录：`src/provider/docs/dev-guide/content-api-2026-12-14.md`（课程与课时读写 API 设计稿，写入面主体归课程云，qtclass 不另起内容写 API）、`src/provider/docs/dev-guide/course-model-integration-2026-12-14.md`（课程模型整合）。
