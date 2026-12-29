# 已知坑位与排查手册

本文件集中记录跨设备恢复、Windows 终端配置与脚本维护时的安全边界、常见故障与回退方法。

## 安全边界

- `.gitignore` 默认拦截 `.env`、私钥、令牌、`mcp_config.json`、`hooks.json`、`会话记录/`、`个人档案*` 与备份文件。
- 不要复制 `.codex/auth.json`、`.dsh/.credentials.yaml` 或任何工具的本地会话数据库。
- `bootstrap.ps1` 与 `bootstrap.sh` 默认不带任何目标 Agent，未显式传入 `-AgentId` / `--agent` 或自定义路径时直接拒绝写入全局规则。

## Windows 商店别名（`WindowsApps`）

- **`pwsh.exe` 命中商店/MSIX 别名**：执行 `(Get-Command pwsh -All).Source`，若只看到 `...\AppData\Local\Microsoft\WindowsApps\pwsh.exe`，说明装的是商店版别名，自动化或沙箱调用可能受限。建议执行 `winget install --id Microsoft.PowerShell -e` 安装独立版，并确认 `C:\Program Files\PowerShell\7` 在 `PATH` 中排在 `WindowsApps` 之前。
- **`python3.exe` 命中应用商店占位符**：Windows Git Bash 或 PowerShell 下直接调用 `python3` 可能返回退出码 `49`。`bootstrap.sh` 已通过探测可用 `python3`/`python` 规避；长期使用建议安装官方 Python 或 `uv` 管理的解释器。

## 各 Agent 终端壳层真实机制

- **Antigravity（`agy`）**：Windows 上的内置 `run_command` 固定由宿主使用 Windows PowerShell 5.1，修改 VS Code 或 Windows Terminal 设置不会改变它。需要 PowerShell 7 语法时请显式调用 `pwsh -NoProfile -Command ...`。
- **OpenAI Codex**：按系统 `PATH` 自动解析 `pwsh` 与 `powershell`。不要盲目写入未经官方文档确认的 TOML 键。
- **DeepSeek Harness（`dsh`）与 VS Code**：VS Code 的 `terminal.integrated.defaultProfile.windows` 仅影响编辑器集成终端；涉及 Agent 自身运行时 Shell 配置前，先查阅该工具当下官方文档。

## VS Code、Windows Terminal 与 Profile 恢复步骤

- **JSON 含注释跳过**：VS Code 或 Windows Terminal 的 `settings.json` 常带 `//` 注释或尾部逗号，PowerShell 5.1 的 `ConvertFrom-Json` 无法无损解析。脚本遇此情况会安全跳过，避免破坏原文件。
- **VS Code 手动设置或恢复**：打开命令面板执行 `Preferences: Open User Settings (JSON)`，添加或修改 `"terminal.integrated.defaultProfile.windows": "PowerShell"`；如需恢复旧终端，改回 `"Windows PowerShell"` 或 `"Command Prompt"`。
- **Windows Terminal 手动设置或恢复**：打开设置（`Ctrl + ,`），在“启动 -> 默认配置文件”中选择 PowerShell（指向 `C:\Program Files\PowerShell\7\pwsh.exe` 的条目）并保存；如需回退，切回“Windows PowerShell”。
- **PowerShell Profile 回退**：脚本写入的内容全部位于 `# >>> agent-dev-bootstrap >>>` 与 `# <<< agent-dev-bootstrap <<<` 之间，删除该区块即可完整还原。

## 编码、换行符与正则细节

- **PowerShell 5.1 编码与 BOM**：含中文的 `.ps1` 文件必须保存为 UTF-8 with BOM，否则 PowerShell 5.1 可能把中文弯引号或字符误判为语法错误；命令行传参请用单引号或英文引号。
- **Windows 换行符转换**：全局 `core.autocrlf=true` 会把 `.sh` 转为 CRLF，导致 Bash 报错。仓库通过 `.gitattributes` 锁定 `.sh`、`.md`、`.json`、`.ps1` 为 LF，并推荐全局采用 `core.autocrlf=input`。
- **正则单词边界与中文**：.NET 正则把中文字符视为 `\w`，中文紧邻 `sk-...` 等密钥时 `\b` 会失效；`log-turn.ps1` 已改为 `(?<![A-Za-z0-9_])...(?![A-Za-z0-9_])`。
- **BSD/GNU `grep` 模式前缀**：`log-turn.sh` 对匹配正则使用 `-e` 参数，避免私钥块特征 `-----BEGIN` 被误解析为选项。
- **单文件大小预算**：Antigravity 单条规则文件上限为 24,000 字节，扩充 `AGENTS.md` 时需控制体积（由 `verify` 脚本自动检查）。
