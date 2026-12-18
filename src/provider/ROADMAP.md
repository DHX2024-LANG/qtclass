# ROADMAP — qtclass-provider

数据面，应用侧集成层：下游 Studio / Lite / Site；上游 **qtcloud-course**（课程/课时内容实体；唯一事实源在课程云 OSS，经课程云 API 提供）与 **qtcloud-auth**（身份）；应用侧只留展示侧车、班级、报名与任务，落在 OSS 桶 `qtclass-provider`。

**v0.1 里的角色 = 契约的落笔处之一，但接口不超前。** 模型未定不浇筑——本阶段只做两件事：把任务链路的模型定义收敛进一版契约，保持既有骨架运行。契约定型后，下方任务链路照契约施工。

已交付（运行中）：服务骨架、FC 部署管道；beta.1 重写为应用侧内容服务（`GET /courses|/cohorts` 原样下发、`GET /me` 转发 qtcloud-auth，学习云依赖与播放器/回写端点下线）；v0.2.0 内容移出二进制——数据不再编进镜像，provider 运行时读取（改内容只传 OSS，不发版），仓内只留内容同步快照；v0.2.1 桶内按云分组 `course/ learn/ crowd/`（`auth/` 组本仓无对象），键与仓内快照目录同构；测试夹具改为合成数据 `tests/fixtures/sample-content/`，测试不读内容快照；**v0.3.0（2026-12-15）回灌**——内容实体（Course / Lesson）改从课程云 API（`<API_BASE>/qtcloud-course` 的 `/courses` `/lessons`）读取，qtclass OSS 只留应用侧侧车 `course/course-meta.json`、`course/lesson-display.json`、`course/examples.json` 与 `learn/cohorts.json`、`crowd/tasks.json`；旧 `course/{courses,lite-courses,lessons}.json` 退出事实源并从桶清理（备份 `_backup/2026-12-15/`）；课程云桶 `source/` 旧 seed 素材同步归档；v0.4.5-alpha.1 起两个课程展示侧车（`course-meta.json` / `lesson-display.json`）彻底移除，展示元数据与课时展示投影归课程云实体。

## v0.1：模型定义进契约（不铺接口）

- [ ] **任务书与任务实例分离**：任务书仓内版本化（修订 = 分叉、合稿 = 裁决），实例 = 派发记录——修订不改实例、回灌不丢轨迹。这是模板 / 实例第一刀在本仓的落点
- [ ] **状态表即流程定义**：五状态迁移逐个接口守卫，不允许绕过
- [ ] **criterion 挂载**：每任务一条判定；判定与反馈是实例侧事件，挂实例不挂任务书
- [x] **内容源与事实源定形**：内容实体归课程云，班级核心字段与报名归学习云 `qtcloud-learn`，qtclass 桶只留展示侧车；旧本地报名存储已清理
- [ ] **真实业务约束进契约**：任务关联订单来源；交付前经不同机器 / 系统验证；报名为周期性意愿确认；记录行动与其效果的对应关系

## 契约后：任务链路照契约施工

「任务下发 → lite 取任务 → 交付 → 回写」经本服务即全部，客户端仍单依赖（studio 已单用户化，不设派发界面）：

- [ ] 任务下发：任务实例 → lite 拉取（按 learner 投影今日任务卡）
- [ ] 交付提交：lite 提交 → studio 批改面收取
- [ ] 任务状态回写：派发 / 提交 / 退回重做 / 通过，落仓内任务模型
- [ ] 单元并入任务：课程 = 任务序列，任务 = 小需求 + 动作 + 判定 + 反馈

## 账号与支付接入（未开工）

身份统一走 qtcloud-auth（RS256 验签），支付走 qtcloud-pay，形成「身份 → 课程 → 学习 → 付费 → 发券」闭环；身份键 `sub` 同源直连（`auth.sub == learner.user_id == account.customer_id`），不建映射表。设计全文（架构、路由与代理表、概念映射、环境变量、风险与注意点）见 [`docs/dev-guide/auth-pay.md`](docs/dev-guide/auth-pay.md)。

- [ ] Phase 0 准备：网关新增 `/qtcloud-pay` 路由；qtclass 注入 `QTPAY_API_BASE_URL` 与 auth 公钥；pay 起独立实例并打通 DB
- [ ] Phase 1 账号服务端校验：provider 加 AuthMiddleware（RS256 验签 + `sub` 注入 context），先对非只读接口启用
- [ ] Phase 2 支付只读接入：PayClient 与钱包查询、流水、券转发路由，客户端钱包页，不影响交易
- [ ] Phase 3 支付交易接入：`/orders`、`/pay`、按学习扣费、按交付发券，对接微信与支付宝渠道并验证回调入账
- [ ] Phase 4 客户端支付入口：Site 价目与报名、Lite 任务付费、Studio 运营发券界面
- [ ] Phase 5 联调与对账：跑 pay 的课堂场景端到端（付费、记额度、扣费、发券），用 `/reconcile/consistency` 与 `/accounts/{id}/statement` 校验

业务口径：付费不是买断课程，是记入账户额度、随学习进度逐次扣除、按交付发券；G、B 端维持询价洽谈，不走在线支付。

## 云回归（回灌）

- **已回归（2026-12-15）**：课程内容实体（Course / Lesson / Scene / Criterion）以课程云 OSS 为唯一事实源，由 qtcloud-course API 提供给本服务（qtclass 不直读课程云桶）；qtclass 桶只留应用侧侧车（展示元数据、课时展示投影、示例）、班级、报名与任务。旧课程内容副本已从桶清理。回归缝 = 客户端契约不变，应用侧零改动（`provider/v0.3.0` + `lite/v0.5.9` + `studio/v0.2.4` 同批上线）。
- **待回归**：学习云按新设计接入——学习云管理**班级**与**学习成果**（学员作品，参考 lite.learn.cloud.quanttide.com），旧的 `Learner × Criterion → Completion` 记账模型废止；qtclass 经 `<API_BASE>/qtcloud-learn` 聚合班级与成果，侧车 `learn/cohorts.json` 与报名降为招生/展示投影。
- **待回归（续）**：任务模型对齐新契约。
- **缓存纪律**：qtclass 侧文件是展示投影与应用数据，不是课程内容事实源，可重建；改内容与上架状态（`Course.online` / `Lesson.status`）走课程云（API / 存储），改展示侧车才动 qtclass 桶。
- 学习云起步路径（回归后）：整合内容生产工具链 → HTML 教学原型试效果 → 蓝图试效果 → 基础数据就绪后链路跑通

## 远期

三端上游调用收敛至本服务，缓存视流量引入；先有真实痛点再立项。
