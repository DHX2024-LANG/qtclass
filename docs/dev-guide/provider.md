# qtclass 与课程云、学习云的关联设计

2026-12-15 更新：课程内容已回归课程云（provider `v0.3.0`）；学习云转向班级与学习成果管理，旧 `Learner × Criterion → Completion` 模型废止。

## 一、领域职责

采用三云分工，qtclass 作为应用集成层：

| 系统 | 核心实体 | 职责 |
|---|---|---|
| 课程云 | Course / Lesson / Scene / Criterion | 定义课程内容与验收标准 |
| 学习云 | Class / Learner / LearnArtifact | 管理班级、学员与学生作品 |
| 办公云 | Artifact | 管理文档、项目、代码等办公产物 |
| qtclass | 应用侧数据与聚合 | 组织招生、报名、课程展示及多云集成 |

## 二、课程云：内容唯一事实源

课程内容实体（Course / Lesson / Scene / Criterion）唯一存储于课程云 OSS 桶 `qtcloud-course-provider`，由 qtcloud-course provider 经 API 提供。

qtclass provider 通过 `<API_BASE>/qtcloud-course` 读取，不直接访问课程云 OSS。采用 5 秒上游超时、60 秒缓存及失败陈旧降级；从未成功读取时返回 503。

课程内容不等于课堂货架。qtclass 通过应用侧投影控制发布：

- 课程：`course-meta.online=true`。
- 课时：存在 `lesson-display` 且 `status=published`。

Studio `/courses` 查看课程云全量内容。

## 三、学习云：班级与学生作品

学习云管理班级、学员归属及学习成果，不再采用旧 Completion 记账模型。

核心实体：

- `Class`：学习班级。
- `Learner`：学员，通过 qtcloud-auth 的 `sub` 关联身份。
- `LearnArtifact`：学生作品，描述学员在学习过程中形成的作品及其班级归属、状态和学习语境。

`LearnArtifact` 属于学习领域，关联办公领域的 `Artifact`，但不拥有或复制 Artifact 实体。

建议关系：

`Class / Learner → LearnArtifact → Artifact`

一个学生作品可以关联多个办公产物，如源代码、项目报告、演示文稿和视频。

学习云作品展示契约参考 [量潮学习云 · 学员作品合集](https://lite.learn.cloud.quanttide.com/)。当前 lite 使用静态 `learners.ts`，provider 接通后替换数据源，页面契约保持不变。

学习云正式 API 契约以学习云仓库为准，qtclass 不预先自造。

## 四、qtclass：应用侧集成

qtclass provider 聚合课程云、学习云及自身侧车数据，服务 Studio / Lite / Site，保持客户端单依赖。

应用侧 OSS 桶 `qtclass-provider`：

- `course/`：课程展示与编排投影，包括 `course-meta.json`、`lesson-display.json`、`examples.json`。
- `learn/`：招生班级 `cohorts.json`、报名记录 `enrollments/{班}/{sub}`。
- `crowd/`：应用侧任务 `tasks.json`。

其中，`cohorts.json` 和 `enrollments/` 属于招生与报名数据，不等于学习云的班级与学习成果事实源。

学习云接入后，班级与学生作品以学习云为准，qtclass 侧车只保留招生和展示投影。

## 五、身份与关联

跨云关联不建立同步表或映射表：

- 身份：使用 qtcloud-auth 的 `sub`。
- 课程：使用课程 slug。
- 班级：使用学习云班级标识。
- 学生作品：由学习云管理，通过 ID 关联办公领域 Artifact。

班级、课程与作品之间的具体关联字段，以学习云正式 API 契约为准。

## 六、回归状态

| 能力 | 状态 |
|---|---|
| 课程内容回归课程云 | 已完成 |
| qtclass 通过 API 读取课程内容 | 已完成 |
| 课程展示侧车与货架过滤 | 已完成 |
| 学习云班级与学生作品接入 | 待恢复 |
| 学习云真实数据替换 lite 静态数据 | 待恢复 |
| 播放器 API | 尚未恢复，Studio 暂用本地资产兜底 |

学习云接入按新模型实施，不恢复旧 `Completion`、`criterion_id` 和 `POST /completions` 关联。

## 七、架构原则

1. 课程云定义教学内容与标准。
2. 学习云管理班级、学员与学生作品。
3. 办公云管理作品载体 Artifact。
4. qtclass 负责应用集成、招生报名与展示。
5. 各领域拥有自己的事实源，通过稳定 ID 和 API 关联，不重复建设实体与映射表。
