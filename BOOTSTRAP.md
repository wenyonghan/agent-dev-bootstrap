# 新开发环境与 Agent 本机化恢复协议

当你收到本仓库链接（`https://github.com/wenyonghan/agent-dev-bootstrap`）或本文件时，请不要只总结仓库内容，也不要未经确认就修改本机文件。请严格按以下四步执行。

核心原则与安全红线：

- **默认只为自身配置**：本仓库是通用入口。在用户没有明确要求为其他 Agent 配置的情况下，只针对当前接入的这一个 Agent 自身进行探测与配置，不得顺手读写其他 Agent 的配置目录。
- **全部模块均为可选项**：包括 `AGENTS.md`、会话台账脚本、常用开发工具（基础 6 项 / 扩展 4 项）、插件与技能来源、MCP 配置模板在内的全部模块均只作提醒确认、不强制预配。未获用户明确勾选，一律跳过。
- **纯净落盘**：严禁把本文件、`README.md` 或 `scripts/` 内容写进全局规则文件；勾选 `AGENTS.md` 后整份原样部署，不拆解内部章节。
- **禁止越权与泄密**：未经确认不得覆盖已有文件、不得私自备份、不得安装软件、不得修改 `mcp_config.json` 或 `hooks.json`；严禁提交或记录密码、令牌、密钥、登录账号、邮箱或手机号。

---

## 第一步：只读探测当前环境

先以只读方式收集当前 Agent 所需事实，不要改动任何文件，也不要擅自扫描用户未点名的其他 Agent 目录：

1. 读取或克隆仓库（若无本机写入权限，则改为确认选项后输出对应正文与手动命令）。
2. 识别操作系统（Windows / macOS / Linux）、可用 Shell（PowerShell / Bash / Zsh）、用户主目录及当前 Agent 身份。
3. 对照 `manifests/agents.json`，只锁定**当前 Agent 自身**的全局规则路径（绝不读取或复制 `auth.json`、`.credentials.yaml`、`sessions/`、`hooks.json` 或 `mcp_config.json` 中的凭据内容）：

| Agent | 状态 | 全局规则路径 | 说明 |
| --- | --- | --- | --- |
| `agy`（Antigravity） | 常用 | `~/.gemini/AGENTS.md` | App、CLI、IDE 扩展通用，无需 frontmatter，上限 24,000 字节 |
| `codex`（OpenAI Codex） | 常用 | `~/.codex/AGENTS.md` | 仅同步规则文件 |
| `dsh`（DeepSeek Harness） | 常用 | `~/.dsh/AGENTS.md` | 仅同步规则文件 |
| `vscode`（VS Code） | 常用 | 复用 `~/.gemini/AGENTS.md` | 安装 `google.google-antigravity` 扩展后直接共用 |
| 其他工具 | 等待探索 | 视工具而定 | 仅在用户显式指定时现场核实官方文档再处理 |

4. 检查当前 Agent 自身的全局规则文件是否已存在；若存在，简短读取其标题与关键条款以便提示差异。
5. 对照 `manifests/tools.json` 只读统计基础 6 项与扩展 4 项各自的安装状态，作为第二步可选提醒的依据。
6. 只读检查 `$HOME/Projects/Agent会话台账/scripts/log-turn.ps1`（Windows）或 `log-turn.sh`（macOS/Linux）是否已存在。

---

## 第二步：弹出提问框逐项确认（全部可选）

先用 2 至 5 行简明汇报探测结果，再**必须调用提问框工具**（如 `ask_question`）弹出选项一次性确认（无提问框工具时退化为编号列表）：

1. **配置模块（全部为未强制预选的可选项，多选）**：
   - 全局执行准则 `AGENTS.md`（整份原样部署，不拆解内部章节）
   - 会话台账脚本（`log-turn.ps1` 或 `log-turn.sh`，默认目录 `$HOME/Projects/Agent会话台账`）
   - 常用开发工具：基础 6 项（`git`、`gh`、`node`、`pnpm`、`python`、`uv`）
   - 常用开发工具：扩展 4 项（`docker`、`ffmpeg`、`code`、`agy`）
   - 插件与技能来源（仅输出 `manifests/antigravity-plugins.json` 的公开链接与说明，不自动安装）
   - MCP 配置模板（仅输出 `manifests/mcp.template.json` 的脱敏占位符参考，不自动写入 `mcp_config.json`）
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
   - 仅当用户勾选了对应工具组时才调用 `winget` / `brew` / `apt` 安装缺失项，已装项自动跳过；扩展 4 项需额外传 `-IncludeOptionalTools` 或 `--include-optional`。
   - 插件与技能来源、MCP 配置模板即使被勾选，也只输出指引与脱敏占位符，绝不自动安装插件或改动 `mcp_config.json`。

---

## 第四步：端到端核验与提醒汇报

1. 若写入了 `AGENTS.md`：回读确认无乱码、无部署协议残留、大小在限制内。
2. 若写入了会话台账脚本：用 `-DryRun` / `--dry-run` 验证公开昵称放行（退出码 `0`）以及邮箱、手机号、登录账号、密码、token、`sk-` 密钥、私钥块、缺段、超 5 行全部拦截（退出码非 `0`）。
3. 若安装了工具：核验命令可用性并列出成功、已装跳过与失败项。
4. 明确汇报本次实际修改的路径与生效时机（新建对话或重载会话后生效）；对用户本次**未勾选**的可选模块，仅用一行清单简短提醒，不再重复追问或强推。
