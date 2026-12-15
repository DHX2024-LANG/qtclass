# qtclass-cli

量潮课堂命令行工具。

## 命令

### skills

内置 agent skills 管理：skill 源文件在 `skills/`（`qtclass-` 前缀命名），编译期嵌入二进制，运行时安装到目标仓的 `.agents/skills/`。

```bash
qtclass skills list                                      # 列出内置 skills
qtclass skills install                                   # 安装全部到当前目录
qtclass skills install --skill <名称>                # 只装指定的
qtclass skills install --dir /path/to/repo               # 装到指定仓
```

### content

课堂内容载荷：读取 qtclass provider 的 `GET /content`，用课程云标准库 `quanttide-course` 的 `LessonContent / Scene / Criterion` 模型校验契约（version、六类集合、课时内嵌课程云内容与引用关系）。

```bash
qtclass content validate --base-url http://localhost:8080
qtclass content validate                       # 读 QTCLASS_PROVIDER_URL，默认 http://localhost:8080
```

校验失败逐条列出命中的契约问题，退出码 1（FINDINGS）；网络或顶层 JSON 错误退出码 2（USAGE）。

## 环境变量

| 变量 | 说明 | 默认值 |
|------|------|--------|
| `QTCLASS_PROVIDER_URL` | qtclass provider 基址（`content validate` 用） | `http://localhost:8080` |

## 退出码

语义单点定义在 `src/core/exit.rs`，各命令只消费，不自带字面量：

| 码 | 常量 | 含义 |
|:--:|------|------|
| 0 | OK | 跑通，无命中 |
| 1 | FINDINGS | 跑通，有命中 |
| 2 | USAGE | 用法或环境错 |
| 3 | NOT_FOUND | 目标缺席（输入写法没错，对象不在） |

## 开发

```bash
cargo build        # 构建
cargo test         # 测试（含退出码冻结锚点与 content 校验）
cargo clippy       # lint
```
