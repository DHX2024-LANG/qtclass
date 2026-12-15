# ROADMAP — qtclass-cli

已立 skills 框架：`qtclass skills list / install`（clap 依赖，skill 源文件在 `skills/`、编译期嵌入二进制；首个 skill `qtclass-crowd-task-clarify` 已迁至 qtcloud-crowd，本仓暂无内置 skill），包版本 `0.1.0-alpha.1`。

已接入课程云 Rust 标准库 `quanttide-course@0.1.0-alpha.2`：新增 `qtclass content validate`（读 provider `GET /content`，按 `LessonContent / Scene / Criterion` 校验契约与引用关系）。

仍无其他产品规划——有真实命令再长：先走脚本，第二处复用出现再立命令，模式对齐 qtcloud-cli（内置 skills 随二进制分发 + 发布链路）。
