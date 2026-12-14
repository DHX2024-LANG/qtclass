# 课程模型整合研究

2026-12-14 研究稿：qtclass 两套课程契约（`courses.json` 与 `lite-courses.json`）如何整合，以及与课程云模型的关系。关联同日的 [课程与课时读写 API 设计](./content-api-2026-12-14.md)——那份的写入面以本篇的键统一为前提。

## 结论

两套契约不是同一份数据的两种形状，而是**同一门课在两个端的两套展示投影，且键与字段已经漂移**。课程云的清单是两者的超集，且其 API 文档已写明“展示层组装属应用侧职责”。因此整合方向不是二选一地合并文件，而是：先统一键、加一致性守卫，再把两契约改造成同一规范清单的投影，等课程云契约定型后回灌。模型未定型前不做物理合并——qtclass ROADMAP 写明“v0.1 的目标只有一件：固定一版数据模型”。

## 三处现状

| | `course/courses.json` | `course/lite-courses.json` | 课程云 CourseList |
|:--|:--|:--|:--|
| 服务谁 | Studio 课程目录（`GET /courses`） | Lite 课程卡（`/content` 的 `courses` 字段） | 学员站清单与内容实体 |
| 课程数 | 5（知识工作、氛围编程、大数据导论、数据工程、生产实习） | 5（AI创意、AI办公、AI编程、AI写作、生产实习） | 10（四段：通识 4、学科 1、领域 3、职业 2） |
| 主键 | `id`（slug 式） | `slug` | `id`（UUID）加 `name`（路由短名） |
| 课程名字段 | `name` | `name` | `title` |
| 结构字段 | `stages[].lessons[]` 嵌套 | `modules[]` 纯字符串 | `lessons[]` 按 `courseId` 外键 |
| 展示字段 | `icon` `badge` `badgeClass` `meta` | `track` `level` `audience` `summary` `online` | 无——其 API 文档声明展示组装归应用侧 |
| 消费方 | Studio `CourseService`，失败回退本地 `assets/course_list.json`（与该文件解析后完全相同） | Lite `Classroom` / `CourseDetail`，课时、班级、示例均按中文课名关联 | 学员站，另有 qtcloud-course 服务端四资源 |

超集关系已核实：课程云 10 门覆盖 `lite-courses` 全部 5 个 slug（同名），覆盖 `courses.json` 4 个 slug；`courses.json` 的 `prod` 与课程云 `production-internship` 是同一门课的两个键。即两套契约是同一目录按端切出的两个窗口，`courses.json` 是微专业五门的路径选择（横跨四段），不是某个段的过滤结果。

## 漂移证据

同键异名：`vibe-coding` 在 `courses.json` 叫氛围编程，在 `lite-courses` 与课程云叫 AI编程。两者的课时标题也已分叉（Studio 侧 `vc1-1 什么是氛围编程`，课程云侧 `lesson1-open-repo`），`courses.json` 很可能是 Studio v0.1 的 mock 存量。同课异键：生产实习在 `courses.json` 是 `prod`，另两处是 `production-internship`。

字段撞名：`level` 在 `lite-courses` 指难度（入门、实训），在课程云新契约指段（通识、学科、领域、职业）；课程云旧清单用 `track` 指段、`level` 指难度，与其新契约也不一致。

无外键关联：`lessons.json`、`cohorts.json`、`examples.json` 的 `course` 全部按中文课名挂靠，改名即静默断链。写入 API 的校验只能守住“名字存在”，守不住“是同一门”。

三份副本：课程云 OSS、qtclass OSS、学员站本地 `public/catalog.json` 各存一份清单。仓内那份与 `lite-courses` 在 `audience`、`summary`、`modules` 上已不一致，且含未转义引号、不是合法 JSON。需核对 OSS 当前对象是何格式，若一致则学员站取数会失败。

选择语义无家可归：课程云的 Program 实体（微专业 → `courseIds`）已被裁剪，注明“仅旧数据兼容”。Studio 五门课的“微专业路径”筛选目前只活在 `courses.json` 自身，整合时需要一个落点。

## 整合原则

内容实体归课程云，展示投影归应用侧。依据有三处：课程云 API 文档“服务端只出内容实体，展示层组装属应用侧职责”；qtclass provider ROADMAP“仓内是缓存不是事实源，回灌以云为准”；provider README“两套契约不合并”的原始理由是服务对象不同，而不是数据应当各存一份。

## 三步走

**第一步，键统一与守卫，立即可做。** 以课程云路由短名为唯一键；确认氛围编程与 AI编程 是否同一门后统一显示名；`prod` 迁到 `production-internship`。补一组跨文件一致性测试：同键必同名，`lessons` 与 `cohorts` 的 `course` 必在 `lite-courses` 名单内，两契约的键集互为课程云键集的子集。只改数据与测试，不动契约。

**第二步，投影化，随写入 API 落地。** 建一份规范清单——内容实体加展示元数据（`icon` `badge` `track` `audience` `summary` `online` 及微专业选择标记），`courses.json` 与 `lite-courses.json` 由 provider 装配时投影生成，手写面只剩一处。这是内容文件键的契约变更，按仓内清单连带改 `fileKeys`、`Assemble`、Lite 解析、e2e 与 CHANGELOG；线上载荷形状冻结，`version` 仍为 1。provider“装配只做拼接、零转写”的注释需改为“投影零手写”。

**第三步，回灌，模型定型后。** 内容实体迁回课程云，provider 改为聚合课程云加应用侧展示元数据文件，两契约投影不变——客户端零改动，这正是 ROADMAP 所说的回归缝。

## 待确认

- 氛围编程与 AI编程是否同一门课；若是，Studio 侧显示名跟着改还是保留微专业语境下的旧名。
- 课程云新契约没有 `status` / `online` 落点，Lite 的 `online: false` 过滤要不要课程云补字段，还是留在展示元数据。
- 微专业选择标记的落点：展示元数据侧车字段，还是恢复 Program 实体。
- 学员站 OSS 上 `courses.json` 的当前格式与合法性（仓内本地副本疑似陈旧且损坏）。
