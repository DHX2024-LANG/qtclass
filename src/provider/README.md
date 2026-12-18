# qtclass-provider

qtclass 的数据面，应用侧集成层：**内容实体（Course / Lesson）只从课程云 API 读取**（`<API_BASE>/qtcloud-course`）；**班级核心字段与报名来自学习云**（`<API_BASE>/qtcloud-learn`）；应用侧侧车（展示元数据、课时展示投影、班级展示投影、示例、任务）在 OSS（桶 `qtclass-provider`，按分组 `course/` `learn/` `crowd/`），provider 运行时聚合后为 Site / Lite / Studio 统一下发；身份转发 qtcloud-auth。二进制不带内容数据——改内容与上架状态走课程云，改展示侧车才传 qtclass 桶，不改代码、不发版。

## 运行

```bash
# 生产形态：内容从 OSS 读（桶名注入；凭证本地用 OSS_ACCESS_KEY_ID/SECRET，FC 上由角色注入）
LISTEN_ADDR=:8080 \
QTCLASS_API_BASE_URL=https://api.quanttide.com \
QTCLASS_CONTENT_BUCKET=qtclass-provider \
QTCLASS_STORE_DRIVER=oss \
QTCLASS_STORE_PATH=qtclass-provider \
go run ./cmd/server

# 开发 / e2e：本地目录直读，改文件立即生效（不重启、不重建）
QTCLASS_CONTENT_DIR=../../tests/fixtures/content go run ./cmd/server
```

内容源（`QTCLASS_CONTENT_DIR` 或 `QTCLASS_CONTENT_BUCKET`）两个都没配就启动失败——内容读不到时线上只会白屏，不如起不来早暴露。

## 环境变量

| 变量 | 默认 | 说明 |
|------|------|------|
| `LISTEN_ADDR` | `:8080` | 监听地址 |
| `QTCLASS_API_BASE_URL` | `https://api.quanttide.com` | 网关基址，派生身份云 `qtcloud-auth`、课程云 `qtcloud-course` 与学习云 `qtcloud-learn` |
| `QTCLASS_CONTENT_BUCKET` | 空 | 侧车所在 OSS 桶（对象在 `course/ learn/ crowd/` 前缀下） |
| `QTCLASS_CONTENT_DIR` | 空 | 本地侧车目录，配了就优先于 OSS；只给开发与 e2e |
| `QTCLASS_COURSE_DIR` | 空 | 本地课程云导出目录（`courses.json` / `lessons.json`）；配了 `QTCLASS_CONTENT_DIR` 但未配本项时用 `<ContentDir>/cloud` |
| `QTCLASS_STORE_DRIVER` | `file` | 报名存储驱动：`file` / `oss` |
| `QTCLASS_STORE_PATH` | `enrollments.json` | `file` 为文件路径，`oss` 为桶名 |
| `QTCLASS_OSS_ENDPOINT` | `https://oss-cn-hangzhou.aliyuncs.com` | OSS endpoint（内容与存储共用） |
| `OSS_ACCESS_KEY_ID` / `OSS_ACCESS_KEY_SECRET` | 空 | 本地凭证；FC 上改用角色注入的 `ALIBABA_CLOUD_*` |

## 接口

公开只读，不校验令牌：

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/courses` | 课程目录契约（`{"courses":[...]}`），Studio 目录与 Lite 共用 |
| GET | `/cohorts` | 班级载荷：核心字段取自学习云 Class，展示投影（signup / note / sections）取自侧车 |
| GET | `/tasks` | 众包任务定义（`{"tasks":[...]}`），与 `/content` 的 tasks 同形、不含学员进度 |
| GET | `/content` | **Lite 内容载荷**：课程、班级、示例、课时、任务一次下发，带 `version`（Lite 按版本判断能否渲染） |
| GET | `/healthz` | 健康检查 |

登录后可用，`Authorization: Bearer <qtcloud-auth 签发的令牌>`：

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/me` | 身份转发，回 qtcloud-auth `/userinfo` 的结果 |
| POST | `/enroll` | 报名一个班，body `{"cohortId":"..."}`；新建回 201，此前报过回 200 并带 `created:false` |
| GET | `/enrollments` | 当前登录人的报名列表（lite 判断「已报名」用） |
| GET | `/admin/enrollments` | 全量明细 + 各班计数，可带 `?cohortId=` 过滤；需身份云 `role=admin`，普通账号 403 |
| PUT | `/admin/cohorts/{id}` | 局部更新学习云 Class，响应合并侧车展示字段；需 `role=admin`；状态只进不退、逐级迁移由服务端守卫 |

`/enroll` 的拒绝面：班不在班级表里 404；班存在但不是 `recruiting` 回 409 并带实际 `status`；内容源读不到回 503——不把内容失联伪装成「班不存在」。

`PUT /admin/cohorts/{id}` 只改 body 中出现的字段（`course` / `name` / `status` / `start` / `quota` / `window` / `apply`，可选字段传空串清空），写入学习云 Class；`signup` / `note` / `sections` 等展示字段留在侧车不改；未知班 404，非法状态 400，回退或跳级 409（`invalid status transition`），写失败 500，上游读不到 503。

## 内容数据

**内容实体：课程云**（`<API_BASE>/qtcloud-course` 的 `/courses` 与 `/lessons`）；**应用侧侧车：OSS 桶 `qtclass-provider`**（对象键 = 本地目录相对路径，两侧同构）：

```
oss://qtclass-provider/
├── course/   course-meta.json · lesson-display.json · examples.json   展示元数据 / 课时投影 / 示例
├── learn/    cohorts.json                                           班级展示投影（核心字段已迁学习云）
└── crowd/    tasks.json                                              众包任务
```

`course-meta.json` 存课程展示/编排元数据（图标/徽标/课程卡文案/难度/阶段编排），`lesson-display.json` 存课时展示投影（Lite 块结构）；课程与课时实体（标题/归属/顺序）一律来自课程云 API。旧 `course/courses.json`、`lite-courses.json`、`lessons.json` 已从桶清理（备份 `_backup/2026-12-15/`），不再作为事实源。

**课堂上架由课程云控制**（课程云是内容库也是货架开关源）：
- 课程级：课程云 `Course.online=true` 才进课堂；
- 课时级：课程云 `Lesson.status=published` 且在 `lesson-display` 里有展示投影；`draft` 或无投影的课时不会下发到 `/content`（深链也取不到）；
- 上架/下架走课程云写入面（改 `online` 或 `status`）；展示元数据仍改侧车。两侧各最多 60 秒生效；Studio `/courses` 只下发 `Course.online=true` 的课程（带 `online` 字段），展示元数据仅作装饰、缺省由客户端兜底。

侧车每次请求读，60 秒缓存：过期重取，取失败给上一份好的；课程云请求超时 5 秒、缓存 60 秒，拉取失败时用上一份好的，从没成功过才 503。任何一份侧车缺失或为空整体 503，不给半份载荷。班级状态与字段变更走管理员接口 `PUT /admin/cohorts/{id}`（写 OSS 后同步刷新缓存）；其余侧车应急改法：

```bash
ossutil cp -r ../../tests/fixtures/content/ oss://qtclass-provider/ --force   # 最多 60 秒生效
```

仓内 `../../tests/fixtures/content/` 是**侧车内容同步快照**，不进镜像、不被服务读取；测试与 e2e 用合成夹具 `../../tests/fixtures/sample-content/`（含 `cloud/` 课程云导出与侧车），不读内容快照。

## 存储

班级核心字段与报名已切换到学习云 `qtcloud-learn`（provider 透传 Bearer，写接口由学习云校验 `role=admin` 与 `sub`）：

- 班级读：学习云 `GET /classes` 与侧车 `learn/cohorts.json` 按 id 合并，核心字段以学习云为准；
- 班级写：`PUT /admin/cohorts/{id}` 更新学习云 Class；
- 报名：`POST /enroll`、`GET /enrollments`、`GET /admin/enrollments` 代理学习云。

旧报名存储驱动（`QTCLASS_STORE_DRIVER` / `QTCLASS_STORE_PATH`、`learn/enrollments/`）已退出写入链路，待收口清理。

读接口返回 error：存储失联回 500，不把「读不到」伪装成「0 条报名」。

## 路线与维护

施工顺序与未完成项见 `ROADMAP.md`；本包的目录约定、加端点流程、发版口径见 `CONTRIBUTING.md`；存储分组与账号支付的取舍见 `docs/dev-guide/`。
