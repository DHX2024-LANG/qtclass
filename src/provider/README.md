# qtclass-provider

qtclass 的数据面，应用侧集成层：内容事实源在 OSS（桶 `qtclass-provider`，按云分组 `course/` `learn/` `crowd/`），provider 运行时读取后为 Site / Lite / Studio 统一下发；身份只转发 qtcloud-auth；唯一写入面是报名记录。二进制不带内容数据——改内容只传 OSS，不改代码、不发版。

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
| `QTCLASS_API_BASE_URL` | `https://api.quanttide.com` | 网关基址，派生唯一上游 `qtcloud-auth`（`<base>/qtcloud-auth`） |
| `QTCLASS_CONTENT_BUCKET` | 空 | 内容所在 OSS 桶（对象在 `course/ learn/ crowd/` 前缀下） |
| `QTCLASS_CONTENT_DIR` | 空 | 本地内容目录，配了就优先于 OSS；只给开发与 e2e |
| `QTCLASS_STORE_DRIVER` | `file` | 报名存储驱动：`file` / `oss` |
| `QTCLASS_STORE_PATH` | `enrollments.json` | `file` 为文件路径，`oss` 为桶名 |
| `QTCLASS_OSS_ENDPOINT` | `https://oss-cn-hangzhou.aliyuncs.com` | OSS endpoint（内容与存储共用） |
| `OSS_ACCESS_KEY_ID` / `OSS_ACCESS_KEY_SECRET` | 空 | 本地凭证；FC 上改用角色注入的 `ALIBABA_CLOUD_*` |

## 接口

公开只读，不校验令牌：

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/courses` | 课程目录契约（`{"courses":[...]}`），Studio 目录与 Lite 共用 |
| GET | `/cohorts` | 班级载荷：招生状态、限额、报名窗口与入口 |
| GET | `/content` | **Lite 内容载荷**：课程、班级、示例、课时、任务一次下发，带 `version`（Lite 按版本判断能否渲染） |
| GET | `/healthz` | 健康检查 |

登录后可用，`Authorization: Bearer <qtcloud-auth 签发的令牌>`：

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/me` | 身份转发，回 qtcloud-auth `/userinfo` 的结果 |
| POST | `/enroll` | 报名一个班，body `{"cohortId":"..."}`；新建回 201，此前报过回 200 并带 `created:false` |
| GET | `/enrollments` | 当前登录人的报名列表（lite 判断「已报名」用） |
| GET | `/admin/enrollments` | 全量明细 + 各班计数，可带 `?cohortId=` 过滤；需身份云 `role=admin`，普通账号 403 |

`/enroll` 的拒绝面：班不在班级表里 404；班存在但不是 `recruiting` 回 409 并带实际 `status`；内容源读不到回 503——不把内容失联伪装成「班不存在」。

## 内容数据

**事实源：OSS 桶 `qtclass-provider`，按云分组**（对象键 = 本地目录相对路径，两侧同构）：

```
oss://qtclass-provider/content/
├── course/   courses.json · lite-courses.json · lessons.json · examples.json   课程与课件
├── learn/    cohorts.json · enrollments/{班}/{sub}                             班级与报名记录
├── crowd/    tasks.json                                                        众包任务
└── auth/     身份事实源在身份云，本仓无对象
```

每次请求读，60 秒缓存：过期重取，取失败给上一份好的（宁可旧一点也不白屏），从没读到过才报错；任何一份缺失或为空整体 503，不给半份载荷。改内容：

```bash
ossutil cp -r ../../tests/fixtures/content/ oss://qtclass-provider/content/ --force   # 最多 60 秒生效
```

`courses.json` 与 `lite-courses.json` 是两套契约，不合并：前者供 Studio 目录，后者供 Lite 页面。仓内 `../../tests/fixtures/content/` 是**内容同步快照**（同样按 `course/ learn/ crowd/` 分组），不进镜像、不被服务读取，供本地 `QTCLASS_CONTENT_DIR` 与上传 OSS 对齐；内容大改后从 OSS 拉一份刷新。测试与 e2e 用合成夹具 `../../tests/fixtures/sample-content/`，不读内容快照。

## 报名存储

报名是唯一写入面，驱动可换：

| 驱动 | 落点 | 说明 |
|------|------|------|
| `file`（默认） | 本地 JSON 文件 | 开发与测试用，生产不用（容器 /tmp 随实例回收即失） |
| `oss` | `learn/enrollments/{班}/{sub}`，一条报名一个对象 | 生产：同人同班同键天然幂等，无整份读改写；读列表只拿键 |

读接口返回 error：存储失联回 500，不把「读不到」伪装成「0 条报名」。

## 路线与维护

施工顺序与未完成项见 `ROADMAP.md`；本包的目录约定、加端点流程、发版口径见 `CONTRIBUTING.md`；存储分组与账号支付的取舍见 `docs/dev-guide/`。
