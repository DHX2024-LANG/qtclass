# 量潮课堂 Lite

学员任务端：微信式外壳——顶部 AppBar「量潮课堂」，底部三页签（课堂 / 实践 / 我的）；实践页以两把尺（需求的精确程度、验收标准的开放程度）筛选任务书。学员在做，不在看。课程与实训都是任务序列。

Web 形态（不发小程序），React + Vite + TypeScript，与 `src/site` 同构；部署走 `.github/workflows/deploy-lite.yml`（`lite/*` tag → OSS 桶 `qtclass-lite` + CDN `lite.class.quanttide.com`）。

课程内容全部来自 qtclass-provider：构建注入 `VITE_QTCLASS_API_BASE_URL`（repo var `QTCLASS_API_BASE_URL`，值 `https://api.quanttide.com/qtclass`），页面启动拉一次 `GET /content`。

账号能力接量潮账号（qtcloud-auth，与身份云 Lite 同一账号系统）：「我的」页未登录点登录卡弹登录窗（登录／注册两态，注册即进登录态），已登录展示账号卡进个人信息页；认证服务地址由构建注入 `VITE_QTCLOUD_AUTH_BASE_URL`（repo var `QTCLOUD_AUTH_BASE_URL`）。

## 开发

```bash
npm install
npm run dev      # 本地预览
npm run build    # tsc + vite 构建
npm run lint
npm test
```

## 结构

```
data/lessons/          # 课时内容库（一文件一课时，静态载荷，文字源自教程仓）
src/
├── models/task.ts     # 任务契约（Task 形状 + 五状态机）（单一事实源）
├── models/lesson.ts   # 课时契约（Lesson 形状 + 步骤块类型）与按课程取已发布课时
├── pages/             # 页签三页：Practice（任务书库）/ Classroom（课堂页课程清单，自 site 迁入）/ Mine（个人页骨架）
│                      # 压入页：TaskDetail（题面 + 题面素材）/ LessonDetail（课时分步正文）/ Feedback（评语与状态）/ MineFeedback（意见反馈），隐藏页签
├── components/        # AppBar / TabBar / Markdown 渲染（GFM）
└── utils/             # frontmatter 解析与剥离
```

## 数据面

契约静态先行：页面只认 `models/task.ts` 的 `Task` 形状，数据源当前为仓内静态载荷；provider v0.2 接通后换数据源，页面不动。提交通道未开放，任务详情只读。

**实践页 = 货架**：当前上架四本业务平台 Lite 测评任务书（qtdata / qtclass / qtcloud / qtconsult）及小说发行工作室任务书，按六步模板产出（立题、定输入、走步骤、交付物、验收、报酬）。旧任务书（19 篇）已整体下架不复活；加载器、状态机与详情/反馈页均保留。库存侧在 `qtcloud-crowd` lite。

**两把尺标签体系已转出**：需求的精确程度 / 验收标准的开放程度（枚举、frontmatter `tags:` 解析、两排筛选、卡片标注）整体迁至 `qtcloud-crowd` lite——货架只管展示，库存管分类与方法。

课时同理：`data/lessons/` 只放静态载荷，页面只认 `models/lesson.ts` 的 `Lesson` 形状；provider 接通后换数据源，页面不动。课时正文的文字与步骤以教程仓为准，这里只换载体、不改写。

## 意见反馈

「我的」页给「意见反馈」入口：登录后写一段原话，经 `POST https://api.quanttide.com/qtcloud-operation/feedbacks` 存进产品运营云，带 `business=qtclass`、`product=qtclass`。地址默认生产网关，需要指别处时设 `VITE_QTCLOUD_OPERATION_API_BASE_URL`。
