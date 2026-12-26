# 新开发环境与 Agent 本机化恢复协议

当你收到本仓库链接（`https://github.com/wenyonghan/agent-dev-bootstrap`）或本文件时，请不要只总结仓库内容，也不要未经确认就修改本机文件。请严格按以下四步执行，帮助用户快速恢复常用开发环境与 Agent 配置。

安全红线：

- 严禁把本文件、`README.md` 或 `scripts/` 内容写进用户的全局规则文件；全局规则只取 `AGENTS.md` 正文。
- 未经用户确认，不得覆盖已有全局规则文件、不得私自创建备份、不得安装软件、不得修改 `mcp_config.json` 或 `hooks.json`。
- 严禁向任何仓库或日志提交密码、令牌、密钥、登录账号、邮箱或手机号。

---

## 第一步：只读探测本机环境

先以只读方式收集以下事实，不要改动任何文件：

1. 克隆或读取仓库（若尚未克隆，先确认本机是否有 `git`；若无本机写入权限，则改为输出定制正文与手动命令）。
2. 识别操作系统（Windows / macOS / Linux）、可用 Shell（PowerShell / Bash / Zsh）与用户主目录。
3. 对照 `manifests/agents.json` 探测常用 Agent 及其全局规则路径（绝不读取或复制 `auth.json`、`.credentials.yaml`、`sessions/`、`hooks.json` 或 `mcp_config.json` 中的凭据内容）：

| Agent | 状态 | 全局规则路径 | 说明 |
| --- | --- | --- | --- |
| `agy`（Antigravity） | 常用 | `~/.gemini/AGENTS.md` | App、CLI、IDE 扩展通用，无需 frontmatter；上限 24,000 字节 |
| `codex`（OpenAI Codex） | 常用 | `~/.codex/AGENTS.md` | 仅同步规则文件 |
| `dsh`（DeepSeek Harness） | 常用 | `~/.dsh/AGENTS.md` | 仅同步规则文件 |
| `vscode`（VS Code） | 常用 | 复用 `~/.gemini/AGENTS.md` | 安装 `google.google-antigravity` 扩展后直接共用，无需重复写入 |
| 其他工具（如 Gemini CLI、Claude Code、OpenCode、Cursor 等） | 等待探索 | 视工具而定 | 暂不作为默认目标，需用户明确要求后现场核实官方文档再处理 |

4. 检查候选全局规则文件是否已存在；若存在，简短读取其标题与关键条款以便提示差异。
5. 对照 `manifests/tools.json` 检查哪些 CLI 工具已安装、哪些缺失。
6. 检查 `$HOME/Projects/Agent会话台账/scripts/log-turn.ps1`（Windows）或 `log-turn.sh`（macOS/Linux）是否已存在。

---

## 第二步：弹出提问框一次性确认

先用 2 至 5 行简明汇报探测结果，再**必须调用提问框工具**（如 `ask_question`）弹出选项一次性确认（若当前 Agent 无提问框工具，退化为编号列表）：

1. **目标 Agent**：默认推荐常用 Agent（`agy`、`codex`、`dsh`、`vscode`，其中 `vscode` 与 `agy` 共用 `~/.gemini/AGENTS.md`），支持多选。其余工具标记为“等待探索”，仅在用户显式指定时再现场确认路径。
2. **恢复模块**（多选）：
   - 全局执行准则 `AGENTS.md`
   - 会话台账脚本（`log-turn.ps1` 或 `log-turn.sh`）
   - 安装 `manifests/tools.json` 中缺失的常用工具
   - 输出 `manifests/antigravity-plugins.json` 与 `manifests/mcp.template.json` 的手动配置指引
3. **已有文件冲突策略**（仅当目标规则文件已存在时提问）：增量合并 / 备份后覆盖 / 仅追加 / 跳过。
4. **个人定制项**：是否保留第六节“禁止小字注释与直角引号”、会话台账目录（默认 `$HOME/Projects/Agent会话台账`）、是否有额外规则调整。

---

## 第三步：预览并执行恢复

1. 先用 `-DryRun`（Windows）或 `--dry-run`（macOS/Linux）预览将要执行的操作：
   - Windows：`powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\bootstrap.ps1 ... -DryRun`
   - macOS / Linux：`bash ./scripts/bootstrap.sh ... --dry-run`
2. 按用户确认后的选项去掉 DryRun 正式执行：
   - 写入 `AGENTS.md` 时统一使用 UTF-8 无 BOM + LF 换行；若部署给 Antigravity，核验单文件大小不超过 24,000 字节。
   - Windows 的 `log-turn.ps1` 必须保存为 UTF-8 with BOM；macOS/Linux 的 `log-turn.sh` 保存为 UTF-8 无 BOM + LF 并执行 `chmod +x`。
   - macOS/Linux 上写入 `AGENTS.md` 时，由 `bootstrap.sh` 自动将第七节的 PowerShell 调用片段替换为对应的 Bash 调用片段。
   - 若用户要求“增量合并”，不要用脚本直接覆盖，改由 Agent 手动合并并保持编号连续、无重复条款。
   - 工具安装涉及 `winget` / `brew` / `apt` 等耗时操作时，放后台或按包管理器逐项执行，已安装项自动跳过。

---

## 第四步：端到端核验与汇报

1. 回读已写入的全局规则文件，确认无乱码、无部署指引残留、格式完整，且符合 Antigravity 等工具的大小限制。
2. 若启用了会话台账脚本，执行 DryRun 自检：
   - 放行用例：5 段齐全、不超过 5 行、含公开平台昵称（如 `抖音昵称 小明 @xiaoming`），期望退出码 `0`。
   - 拦截用例：电子邮箱、手机号、登录账号、密码、token、`sk-` API 密钥、私钥块、缺段、超 5 行，期望退出码非 `0`。
3. 如安装了 CLI 工具，检查对应命令版本并汇报成功与跳过/失败项。
4. 明确列出本次写入的全部路径、生效方式（新建对话或重载会话后生效），以及需要用户手动完成的步骤（如填入 `mcp.template.json` 真实凭据、安装 Antigravity 插件或 Cursor UI 粘贴）。
