# 课程与课时维护

一句话：**内容的事实源在 OSS，不在代码里**。改内容 = 改 JSON 传 OSS，不改代码、不发版，最多 60 秒生效。

## 内容住哪

事实源是 OSS 桶 `qtclass-provider`，对象键与仓内 `tests/fixtures/content/` 目录同构。课程与课时四份文件都在 `course/` 分组：

| 对象键 | 谁在用 | 管什么 |
|:-------|:-------|:-------|
| `course/lite-courses.json` | 课程站（Lite）课程页 | 课程卡：`name` `slug` `track` `level` `audience` `summary` `modules` `online` |
| `course/lessons.json` | 课程站课时页 | 课时正文：`steps`（步骤 + 展示块）、`kicker`、`phase`、`tip`、`foot` |
| `course/examples.json` | 课程主页示例区 | 按 `course` 课程名挂到对应课程下 |
| `course/courses.json` | Studio 课程目录（`GET /courses`） | 与 Lite 课程卡是**两套契约，不合并**：前者供 Studio 目录，后者供 Lite 页面 |

provider 每次请求读、60 秒缓存，经 `GET /content` 一次下发（带 `version`，当前为 1）；任何一份缺失或为空整体 503，不给半份载荷。

### 关联关系

- 课时挂在课程上靠**课程名同源**：`lessons[].course` 必须等于 `lite-courses[].name`，对不上这节课就不会出现在课程主页。
- 路由用 `slug`（英文短名），与中文课名解耦；改中文课名不影响链接。
- 课时顺序按 `name` 字典序排（顺序靠课时名前缀编号，如 `kw1-1`），同一 `phase` 分组展示；不分阶段的课不填 `phase`。
- `status` 为 `draft` 的课时不对外，`published` 才出现在课程主页与列表——新课先写完再翻状态。
- `online: false` 的课程不出现在课程清单卡里。

## 一次改动怎么走（不发版）

1. **改仓内快照** `tests/fixtures/content/course/*.json`。线上已有改动时先反向拉一份，别在旧快照上改：
   ```bash
   ossutil cp -r oss://qtclass-provider/course/ tests/fixtures/content/course/ --force
   ```
2. **校验 JSON 合法**（provider 读到坏 JSON 会让整份 `/content` 报错）：
   ```bash
   python3 -m json.tool tests/fixtures/content/course/lessons.json > /dev/null
   ```
3. **上传**（对象键与本地目录同构，覆盖传）：
   ```bash
   ossutil cp -r tests/fixtures/content/ oss://qtclass-provider/ --force
   ```
4. **等最多 60 秒**（provider 读缓存 TTL），验证线上拿到新内容：
   ```bash
   curl -s https://api.quanttide.com/qtclass/content | head -c 300
   ```
5. 刷新课程站页面确认。取失败时 provider 回退上一份旧内容，所以「页面没变」先想到缓存，再想到是不是传错了键。

## 快照与线上要对齐

`tests/fixtures/content/` 是**内容同步快照**（用于 `ossutil` 上传 OSS 与本地目录直读，不进镜像、不被服务读取），不是事实源——改它不等于改了线上，改了线上要回来改它，保证本地快照与线上对齐。测试与 e2e 不读这份快照：一律使用合成夹具 `tests/fixtures/sample-content/`（或测试内联合成数据），不拿真实内容、真实站点或真实链接当测试夹具。

## 什么时候才需要动代码

| 改什么 | 连带改动 |
|:-------|:---------|
| 新增一类内容文件 | `src/provider/internal/content/source.go` 的 `fileKeys` → OSS 对象 → 仓内快照 → `Assemble` 载荷字段 → lite 解析与 e2e 断言 → CHANGELOG。这是**契约变更**，不是加一个文件 |
| 改载荷结构或 `version` | `internal/content/content.go` 的 `ContentVersion` → lite 侧 `SUPPORTED_CONTENT_VERSION` → e2e 断言 → CHANGELOG。lite 对不认识的版本直接提示版本号，不猜字段 |
| 改 provider 端点 | 端点 → README 接口表 → 网关路由（`categories/quanttide-platform/scripts/api-gateway/deploy.sh` 手工补）→ CHANGELOG → 测试 |

纯内容改动（增删改课程、课时、示例）**不触发以上任何一项**。

## 边界

- 不在 `src/lite/` 新增课程内容数据文件——lite 只留壳（页面、路由、样式、文案）。
- 不把内容塞回二进制：没有 `go:embed`，恢复它等于「改一个字发一次版」。
- lite 的页面文案、路由、样式改动归 lite，不走 OSS。

## 验证

- **本地改内容**：`QTCLASS_CONTENT_DIR=../../tests/fixtures/content go run ./cmd/server`，改文件立即生效，不用重启。
- **改了端点、lite 取数或 `version`**：仓根跑 `./tests/provider-lite-e2e.sh`（起 provider、校验 `/content` 与跨域预检、以其为内容源构建 lite、无头浏览器验渲染），必跑。
- **lite 单测**：`cd src/lite && npm test`；夹具用合成数据（`tests/fixtures/sample-content/`，经 `src/lite/src/test/content.ts` 装载），不要引用 `tests/fixtures/content/` 的内容同步快照。
