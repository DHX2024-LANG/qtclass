# 课程模型统一决策（2026-12-15）

承接 [课程模型整合研究](./course-model-integration-2026-12-14.md) 与父仓 ROADMAP 0.3.0：统一 qtclass 与 qtcloud-course 业务建模，让 qtclass 逐渐依赖 qtcloud-course 为底层。本篇记录阶段 1–2 的裁决与落地口径。

## 裁决汇总

| 问题 | 裁决 |
|---|---|
| 同一门课异名 | `vibe-coding` 同一门课；对外显示名统一 **AI编程**（课程云与 Lite 已用；Studio 目录同步）；`data/profile` 作为研发档案保留概念词「氛围编程/vibe coding」与历史表述，展示名以课程云 `title` 为准 |
| 同一门课异键 | 统一键 **`production-internship`**（`prod` 退出）；唯一键取路由短名（slug 式），显示名取 `title`/`name` 展示字段 |
| 内容外键 | `lessons` / `cohorts` / `examples` 的 `course` 一律绑定**课程键**，不再用中文课名 |
| `level` 撞名 | 保留 `level` 为标准字段不更名；明确映射：qtclass `track`（通识/学科/领域/职业）对应课程云 `Course.level`（段），qtclass `level` 语义为难度（入门/实训/进阶） |
| 展示/编排元数据 | `icon` `badge` `badgeClass` `meta` `track` `audience` `summary` `modules` 归**应用侧侧车**，不进课程云 `Course` |
| `online` / `status` | 归**应用侧侧车**（`online`），课程云不补字段 |
| 微专业选择标记 | 归**应用侧侧车**（课程云 Program 已裁剪） |
| 课时正文形态 | 内容实体以课程云 `Scene.body`（Markdown）/ `videoUrl` + `steps`（视频）为正本；qtclass 的 `steps[].blocks` 五类块结构是**展示投影**，不写入课程云模型，回灌时由应用侧转换 |
| 课程清单下发路径 | 唯一事实源 = 课程云 OSS 的课程清单（新契约 `{courses, lessons}`，`/courses.json`）；学员站直接拉取；qtclass 侧文件是缓存/投影。旧 `catalog.json`（旧模型、含未转义引号、本地忽略文件）废弃 |

## 阶段 1 已落地（qtclass 仓）

- `tests/fixtures/content/course/courses.json`：`vibe-coding` 显示名 → AI编程；`prod` → `production-internship`
- `tests/fixtures/content/{course/lessons,learn/cohorts,course/examples}.json`：`course` 外键由中文课名改为课程键
- `tests/fixtures/sample-content/**`：同步改为课程键（`level` 保留为标准字段）
- Lite：模型与消费方（`CourseDetail` / `Classroom` / `AppBar` / `Mine`）改按 `slug` 认亲；`Mine` 展示仍取课程显示名
- Studio：`assets/course_list.json`、`isProd`、测试夹具同步新键与新名
- 一致性守卫：`tests/fixtures/sample-content` 单测见 `src/provider/internal/content/consistency_test.go`；内容快照与跨仓键集检查见父仓 `scripts/check-content.py`

## 已完成（阶段 2 后半与阶段 3，2026-12-15）

- 课程云 provider：写入面鉴权（qtcloud-auth）、校验与 ETag、稳定版 `provider/v0.2.0`、IaC 收口
- 回灌：qtclass provider 聚合课程云 API 内容实体 + 应用侧侧车（`provider/v0.3.0`），旧 qtclass OSS 课程文件退出事实源并从桶清理；课程云桶旧 `source/` 素材归档到 `_backup/2026-12-15/`
- 客户端同批：`lite/v0.5.9`（按 slug 认亲）、`studio/v0.2.4`（`prod` 迁 `production-internship`）；线上 `/content` 5 课 / 24 课时，`/courses` 3 课
- 回归验收与 CI 常驻守卫：父仓 Guard（钉版一致 + 内容键一致性 + 档案 JSON 合法），provider 夹具键一致性测试
- 边界：**课程云 OSS 是内容实体唯一事实源，qtcloud-course 通过 API 提供给 qtclass**（qtclass 不直读课程云桶）；qtclass 桶只留展示侧车、班级、报名与任务
