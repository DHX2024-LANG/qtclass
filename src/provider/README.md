# qtclass-provider

qtclass 的数据面，应用侧集成层：**内容实体（Course / Lesson）只从课程云 API 读取**（`<API_BASE>/qtcloud-course`）；**众包任务定义唯一来自 qtcloud-crowd 的 `published` 任务**（`<API_BASE>/qtcloud-crowd/api/tasks?status=published`，不可用时回 503）；**班级核心字段与报名来自学习云**（`<API_BASE>/qtcloud-learn`）；应用侧侧车（示例、班级展示投影）在 OSS（桶 `qtclass-provider`，按分组 `course/` `learn/`），provider 运行时聚合后为 Site / Lite / Studio 统一下发；身份转发 qtcloud-auth。二进制不带内容数据——改内容与上架状态走课程云，改任务走众包云，改展示侧车才传 qtclass 桶，不改代码、不发版。

## 运行

```bash
# 生产形态：内容从 OSS 读（桶名注入；凭证本地用 OSS_ACCESS_KEY_ID/SECRET，FC 上由角色注入）
LISTEN_ADDR=:8080 \
QTCLASS_API_BASE_URL=https://api.quanttide.com \
QTCLASS_CONTENT_BUCKET=qtclass-provider \
go run ./cmd/server

# 开发 / e2e：本地目录直读，改文件立即生效（不重启、不重建）
QTCLASS_CONTENT_DIR=../../tests/fixtures/content go run ./cmd/server
```

内容源（`QTCLASS_CONTENT_DIR` 或 `QTCLASS_CONTENT_BUCKET`）两个都没配就启动失败——内容读不到时线上只会白屏，不如起不来早暴露。

## 环境变量

| 变量 | 默认 | 说明 |
|------|------|------|
| `LISTEN_ADDR` | `:8080` | 监听地址 |
| `QTCLASS_API_BASE_URL` | `https://api.quanttide.com` | 网关基址，派生身份云 `qtcloud-auth`、课程云 `qtcloud-course`、众包云 `qtcloud-crowd` 与学习云 `qtcloud-learn` |
| `QTCLASS_CONTENT_BUCKET` | 空 | 侧车所在 OSS 桶（对象在 `course/ learn/` 前缀下） |
| `QTCLASS_CONTENT_DIR` | 空 | 本地侧车目录，配了就优先于 OSS；只给开发与 e2e |
| `QTCLASS_COURSE_DIR` | 空 | 本地课程云导出目录（`courses.json` / `lessons.json`）；配了 `QTCLASS_CONTENT_DIR` 但未配本项时用 `<ContentDir>/cloud` |
| `QTCLASS_OSS_ENDPOINT` | `https://oss-cn-hangzhou.aliyuncs.com` | OSS endpoint（侧车） |
| `OSS_ACCESS_KEY_ID` / `OSS_ACCESS_KEY_SECRET` | 空 | 本地凭证；FC 上改用角色注入的 `ALIBABA_CLOUD_*` |
| `QTCLOUD_PAY_API_BASE` | 空 | 支付云基址（如 `https://api.quanttide.com/qtcloud-pay`）；与 qtcloud-auth 服务账号凭据同时配置才启用支付代理 |
| `QTCLOUD_AUTH_CLIENT_ID` / `QTCLOUD_AUTH_CLIENT_SECRET` | 空 | qtcloud-auth 服务账号凭据，以 `client_credentials` 换取短期服务 JWT；与支付云基址同时配置才启用支付代理 |

## 接口

公开只读，不校验令牌：

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/courses` | 课程目录契约（`{"courses":[...]}`），Studio 目录与 Lite 共用 |
| GET | `/cohorts` | 班级载荷：核心字段取自学习云 Class，展示投影（signup / note / sections）取自侧车 |
| GET | `/tasks` | 众包任务定义（`{"tasks":[...]}`）：qtcloud-crowd `published` 任务唯一来源，不可用回 503；与 `/content` 的 tasks 同形、不含学员进度 |
| GET | `/content` | **Lite 内容载荷**：课程、班级、示例、课时、任务一次下发，带 `version`（Lite 按版本判断能否渲染） |
| GET | `/healthz` | 健康检查 |

登录后可用，`Authorization: Bearer <qtcloud-auth 签发的令牌>`：

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/me` | 身份转发，回 qtcloud-auth `/userinfo` 的结果 |
| POST | `/enroll` | 报名一个班，body `{"cohortId":"..."}`；新建回 201，此前报过回 200 并带 `created:false` |
| GET | `/enrollments` | 当前登录人的报名列表（lite 判断「已报名」用） |
| GET | `/admin/enrollments` | 全量明细 + 各班计数，可带 `?cohortId=` 过滤；需身份云 `role=admin`，普通账号 403 |
| `PUT` | `/admin/cohorts/{id}` | 局部更新学习云 Class，响应合并侧车展示字段；需 `role=admin`；状态只进不退、逐级迁移由服务端守卫 |

支付代理（需登录；未配置 `QTCLOUD_PAY_API_BASE` 或 qtcloud-auth 服务账号凭据时回 503 `pay unavailable`）：

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/wallet` | 当前登录人账户与余额；按 `customer_id = sub` 幂等查建 |
| GET | `/wallet/transactions` | 交易流水，透传 `limit` / `offset` |
| GET | `/wallet/coupons` | 优惠券列表 |
| GET | `/wallet/vouchers` | 代金券列表 |
| POST | `/orders` | 下单并结算；服务端注入 `account_id` / `customer_id`，`order_id` 缺失时取 `Idempotency-Key` 头 |
| GET | `/orders/{id}` | 订单查询，校验归属当前登录人 |
| POST | `/pay` | 发起微信 JSAPI / 支付宝网页支付（透传 qtcloud-pay `/pay`） |
| GET | `/pay/query/{id}` | 支付状态查询，映射到 qtcloud-pay `GET /query/{order_id}` |
| POST | `/admin/wallet/coupons` | 运营按 `customer_id` 发优惠券；需 `role=admin` |
| POST | `/admin/wallet/vouchers` | 运营按 `customer_id` 发代金券；需 `role=admin` |

`/enroll` 的拒绝面：班不在班级表里 404；班存在但不是 `recruiting` 回 409 并带实际 `status`；内容源读不到回 503——不把内容失联伪装成「班不存在」。

`PUT /admin/cohorts/{id}` 只改 body 中出现的字段（`course` / `name` / `status` / `start` / `quota` / `window` / `apply`，可选字段传空串清空），写入学习云 Class；`signup` / `note` / `sections` 等展示字段留在侧车不改；未知班 404，非法状态 400，回退或跳级 409（`invalid status transition`），写失败 500，上游读不到 503。

## 内容数据

**内容实体：课程云**（`<API_BASE>/qtcloud-course` 的 `/courses` 与 `/lessons`）；**应用侧侧车：OSS 桶 `qtclass-provider`**（对象键 = 本地目录相对路径，两侧同构）：

```
oss://qtclass-provider/
├── course/   examples.json                                             示例
└── learn/    cohorts.json                                           班级展示投影（核心字段已迁学习云）
```

**任务定义唯一来自 qtcloud-crowd**：生产与本地联调都读 `<API_BASE>/qtcloud-crowd/api/tasks?status=published`，只取 qtclass 任务书字段（`slug/title/description/detail`）；众包不可用、返回旧形状或解析失败时 `/tasks` 与 `/content` 回 503，不再保留侧车副本。本地开发与测试用合成夹具 `tests/fixtures/sample-content/crowd/tasks.json`（由 `NewDirCrowd` 读取，仅本地模式）。众包侧任务生命周期 `status` 不进入任务定义，`taskProgress` 当前默认 `todo`（后续归学习云）。

课程与课时的全部内容与展示投影（展示/编排元数据、Lite 块结构）一律来自课程云 API；`course-meta.json` / `lesson-display.json` 已彻底移除。旧 `course/courses.json`、`lite-courses.json`、`lessons.json` 已从桶清理，不再作为事实源。

**课堂上架由课程云控制**（课程云是内容库也是货架开关源）：
- 课程级：课程云 `Course.online=true` 才进课堂；
- 课时级：课程云 `Lesson.status=published`；`draft` 课时不会下发到 `/content`（深链也取不到）；
- 上架/下架走课程云写入面（改 `online` 或 `status`）；展示元数据仍改侧车。两侧各最多 60 秒生效；Studio `/courses` 只下发 `Course.online=true` 的课程（带 `online` 字段），展示元数据仅作装饰、缺省由客户端兜底。

侧车每次请求读，60 秒缓存：过期重取，取失败给上一份好的；课程云请求超时 5 秒、缓存 60 秒，拉取失败时用上一份好的，从没成功过才 503。任何一份侧车缺失或为空整体 503，不给半份载荷。班级状态与字段变更走管理员接口 `PUT /admin/cohorts/{id}`（写学习云 Class，不写侧车）；其余侧车应急改法：

```bash
ossutil cp -r ../../tests/fixtures/content/ oss://qtclass-provider/ --force   # 内容侧车，最多 60 秒生效
```

仓内 `../../tests/fixtures/content/` 是**侧车内容同步快照**，不进镜像、不被服务读取；测试与 e2e 用合成夹具 `../../tests/fixtures/sample-content/`（含 `cloud/` 课程云导出与侧车），不读内容快照。

## 存储

班级核心字段与报名已切换到学习云 `qtcloud-learn`（provider 透传 Bearer，写接口由学习云校验 `role=admin` 与 `sub`）：

- 班级读：学习云 `GET /classes` 与侧车 `learn/cohorts.json` 按 id 合并，核心字段以学习云为准；
- 班级写：`PUT /admin/cohorts/{id}` 更新学习云 Class；
- 报名：`POST /enroll`、`GET /enrollments`、`GET /admin/enrollments` 代理学习云。

旧的本地报名 store、`QTCLASS_STORE_DRIVER` / `QTCLASS_STORE_PATH` 与 `learn/enrollments/` 写入/读取代码已清理；qtclass 不再写班级核心字段或报名到自身 OSS。

读接口失败回 503 并带明确错误文案，不把「读不到」伪装成「0 条报名」。

## 路线与维护

施工顺序与未完成项见 `ROADMAP.md`；本包的目录约定、加端点流程、发版口径见 `CONTRIBUTING.md`；存储分组与账号支付的取舍见 `docs/dev-guide/`。
