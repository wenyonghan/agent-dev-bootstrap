# 新开发环境与 Agent 本机化恢复协议

当你收到本仓库链接（`https://github.com/wenyonghan/agent-dev-bootstrap`）或本文件时，请不要只总结仓库内容，也不要未经确认就修改本机文件。请严格按以下四步执行。

核心原则与安全红线：

- **默认只为自身配置**：本仓库是通用入口。在用户没有明确要求为其他 Agent 配置的情况下，只针对当前接入的这一个 Agent 自身进行探测与配置，不得顺手读写其他 Agent 的配置目录。
- **全部模块均为可选项**：包括 `AGENTS.md`、会话台账脚本、常用开发工具（`base` / `cli` / `shell` / `extended` 四组，支持按组或按单项）、环境配置与只读检查项在内的全部模块均只作提醒确认、不强制预配。未获用户明确勾选，一律跳过。
- **纯净落盘**：严禁把本文件、`README.md` 或 `scripts/` 内容写进全局规则文件；勾选 `AGENTS.md` 后整份原样部署，不拆解内部章节。
- **禁止越权、编造与泄密**：未经确认不得覆盖已有文件、不得私自备份、不得安装软件、不得修改 `mcp_config.json` 或 `hooks.json`；修改任何 Agent 的 Shell 配置前必须先核实该 Agent 官方文档，严禁编造未核实的配置键；严禁提交或记录密码、令牌、密钥、登录账号、邮箱或手机号。

---

## 第一步：只读探测当前环境

先以只读方式收集当前 Agent 所需事实，不要改动任何文件，也不要擅自扫描用户未点名的其他 Agent 目录：

1. 读取或克隆仓库（若无本机写入权限，则改为确认选项后输出对应正文与手动命令）。
2. 识别操作系统（Windows / macOS / Linux）、可用 Shell（`pwsh` / Windows PowerShell 5.1 / Bash / Zsh）、用户主目录及当前 Agent 身份。
3. 对照 `manifests/agents.json`，只锁定**当前 Agent 自身**的全局规则路径（绝不读取或复制 `auth.json`、`.credentials.yaml`、`sessions/`、`hooks.json` 或 `mcp_config.json` 中的凭据内容）：

| Agent | 状态 | 全局规则路径 | 说明 |
| --- | --- | --- | --- |
| `agy`（Antigravity） | 常用 | `~/.gemini/AGENTS.md` | App、CLI、IDE 扩展通用，无需 frontmatter，上限 24,000 字节；Windows 上 `run_command` 固定宿主 PS 5.1 |
| `codex`（OpenAI Codex） | 常用 | `~/.codex/AGENTS.md` | 仅同步规则文件；Windows 按 `PATH` 解析 `pwsh`/`powershell`，改配置前先核实官方文档 |
| `dsh`（DeepSeek Harness） | 常用 | `~/.dsh/AGENTS.md` | 仅同步规则文件；改配置前先核实官方文档 |
| `vscode`（VS Code） | 常用 | 复用 `~/.gemini/AGENTS.md` | 安装 `google.google-antigravity` 扩展后直接共用；集成终端可独立设为 PowerShell 7 |
| 其他工具 | 等待探索 | 视工具而定 | 仅在用户显式指定时现场核实官方文档再处理 |

4. 检查当前 Agent 自身的全局规则文件是否已存在；若存在，简短读取其标题与关键条款以便提示差异。
5. 对照 `manifests/tools.json` 只读统计 `base`（6 项）、`cli`（5 项）、`shell`（4 项）、`extended`（4 项）的安装状态；Windows 上额外检查 `pwsh.exe` 与 `python3.exe` 是否命中 `WindowsApps` 商店别名。
6. 只读检查 `$HOME/Projects/Agent会话台账/scripts/log-turn.ps1`（Windows）或 `log-turn.sh`（macOS/Linux）是否已存在。
7. 可调用恢复脚本的只读检查开关（`-CheckEnvironment` 或 `--check-env`）查看 `WindowsApps` 别名、WSL2 状态、SSH 密钥是否存在、Git `user.name`/`user.email` 是否已设与 `gh auth` 状态（仅报状态，绝不打印私密值）。

---

## 第二步：弹出提问框逐项确认（全部可选）

先用 2 至 5 行简明汇报探测结果，再**必须调用提问框工具**（如 `ask_question`）弹出选项一次性确认（无提问框工具时退化为编号列表）：

1. **配置模块（全部为未强制预选的可选项，多选）**：
   - 全局执行准则 `AGENTS.md`（整份原样部署，不拆解内部章节）
   - 会话台账脚本（`log-turn.ps1` 或 `log-turn.sh`，默认目录 `$HOME/Projects/Agent会话台账`）
   - 常用开发工具：`base` 组 6 项（`git`、`gh`、`node`、`pnpm`、`python`、`uv`）
   - 常用开发工具：`cli` 组 5 项（`ripgrep`、`fd`、`jq`、`fzf`、`7zip`）
   - 常用开发工具：`shell` 组 4 项（独立版 `pwsh`、`windows-terminal`、`starship`、`jetbrains-mono-nerd-font`）
   - 常用开发工具：`extended` 组 4 项（`docker`、`ffmpeg`、`code`、`agy`）
   - 如用户只想装其中某几项，改为传 `-ToolNames` / `--only` 精确指定
   - Git UTF-8 与换行符基线（`core.autocrlf=input`、`core.quotepath=false`、`core.longpaths=true`）
   - 轻量 PowerShell Profile（以起止标记区块幂等追加 UTF-8 编码配置，已装 `starship` 时可选启用）
   - VS Code 默认终端设为 `"PowerShell"`（Windows）
   - Windows Terminal 默认配置指向独立版 `pwsh 7`（Windows）
   - 只读环境与身份检查（`WindowsApps` 别名、WSL2、SSH 密钥、Git 身份、`gh auth` 状态）
2. **目标范围**：明确告知默认仅作用于当前 Agent 自身；仅在用户明确点名还要配置其他 Agent 时，才追加对应目标。
3. **冲突处理策略**（仅当用户勾选了 `AGENTS.md` 且当前 Agent 规则文件已存在时提问）：增量合并 / 备份后覆盖 / 仅追加 / 跳过。
4. **台账目录**（仅当用户勾选了会话台账脚本且希望更换默认路径时调整）。

---

## 第三步：预览并按勾选执行

仅执行用户在第二步明确勾选的模块；未勾选项不得执行任何写入或安装：

1. 调用恢复脚本时**必须显式传入 `-AgentId <当前Agent>`（Windows）或 `--agent <当前Agent>`（macOS/Linux）**，脚本未收到目标 Agent 参数时会直接拒绝写入全局规则，防止误改其他 Agent：
   - Windows 预览：`powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\bootstrap.ps1 -AgentId <agy|codex|dsh|vscode> ... -DryRun`
   - macOS / Linux 预览：`bash ./scripts/bootstrap.sh --agent <agy|codex|dsh|vscode> ... --dry-run`
2. 确认预览无误后去掉 DryRun 执行：
   - `AGENTS.md` 统一保存为 UTF-8 无 BOM + LF；若目标是 Antigravity，核验不超过 24,000 字节。
   - Windows `log-turn.ps1` 必须保存为 UTF-8 with BOM；macOS/Linux `log-turn.sh` 保存为 UTF-8 无 BOM + LF 并执行 `chmod +x`。
   - macOS/Linux 上由 `bootstrap.sh` 自动将第七节的 PowerShell 调用片段替换为对应的 Bash 调用片段。
   - 若用户要求“增量合并”，改由 Agent 手动合并并保持编号连续、无重复条款。
   - 仅当用户勾选了对应工具组或单项时才调用 `winget` / `brew` / `apt` 安装缺失项，已装项自动跳过；支持 `-ToolGroups` / `-ToolNames` 或 `--groups` / `--only`。
   - **Agent 终端指向 `pwsh 7` 的三层边界**：先安装独立版 `pwsh 7`（提醒避开 `WindowsApps` 商店别名并保持 `C:\Program Files\PowerShell\7` 在 `PATH` 前部）；再按勾选修改 VS Code / Windows Terminal 默认终端；若涉及修改某 Agent 自身配置文件的 Shell 项，必须先查阅该 Agent 当下官方文档确认真实配置键，绝不凭印象或第三方博客硬写。
   - VS Code 与 Windows Terminal 的 `settings.json` 若含注释或非标 JSON，脚本会安全跳过并输出手动添加片段，绝不破坏原文件。
   - `WSL2` 仅做状态检查与手动命令提示，绝不自动提权启用或触发重启。

---

## 第四步：端到端核验与提醒汇报

1. 若写入了 `AGENTS.md`：回读确认无乱码、无部署协议残留、大小在限制内。
2. 若写入了会话台账脚本：用 `-DryRun` / `--dry-run` 验证公开昵称放行（退出码 `0`）以及敏感信息、缺段、超 5 行全部拦截（退出码非 `0`）。
3. 可运行 `scripts/verify.ps1`（Windows）或 `scripts/verify.sh`（macOS/Linux）执行仓库级一致性自检；常见坑位与回退方法见 `TROUBLESHOOTING.md`。
4. 若安装了工具或修改了终端/Git/Profile 配置：核验命令可用性与实际值，列出成功、已装跳过、安全跳过与失败项。
5. 明确汇报本次实际修改的路径与生效时机（新建对话或重载终端/会话后生效）；对用户本次**未勾选**的可选模块，仅用一行清单简短提醒，不再重复追问或强推。
