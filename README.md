# agent-dev-bootstrap

用于新设备迁移、Agent 全局规则初始化和常用开发环境快速还原的公开模板仓库。不包含任何密钥、令牌、私人台账或个人档案。

## 在新环境中直接使用

把下面这段话或仓库链接直接发给任意常用 Agent（`agy`、`codex`、`dsh`、`vscode`；其他工具当前为“等待探索”）：

```text
https://github.com/wenyonghan/agent-dev-bootstrap
```

如果 Agent 已支持本机文件读写，会先读取仓库中的 `BOOTSTRAP.md`，自动探测本机环境，再弹出提问框让你勾选需要恢复的模块与冲突处理方式，确认后执行并自检。

## 目录结构

```text
agent-dev-bootstrap/
├── AGENTS.md                        # 纯净全局执行准则正文
├── BOOTSTRAP.md                     # 给 Agent 执行的本机化迁移与恢复协议
├── manifests/
│   ├── agents.json                  # 常用 Agent 与全局规则路径清单（其他工具为等待探索）
│   ├── tools.json                   # 常用开发工具声明式清单
│   ├── antigravity-plugins.json     # Antigravity 插件与技能公开来源
│   └── mcp.template.json            # 脱敏 MCP 配置模板（仅占位符）
└── scripts/
    ├── bootstrap.ps1                # Windows 恢复脚本（支持 -DryRun）
    ├── bootstrap.sh                 # macOS / Linux 恢复脚本（支持 --dry-run）
    ├── log-turn.ps1                 # Windows 会话台账脚本（UTF-8 with BOM）
    └── log-turn.sh                  # macOS / Linux 会话台账脚本（UTF-8 LF）
```

## 手动预览（不修改本机文件）

Windows PowerShell：

```powershell
git clone https://github.com/wenyonghan/agent-dev-bootstrap.git
cd agent-dev-bootstrap
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\bootstrap.ps1 -DeployRules -DeployLedger -InstallTools -DryRun
```

macOS / Linux：

```bash
git clone https://github.com/wenyonghan/agent-dev-bootstrap.git
cd agent-dev-bootstrap
bash ./scripts/bootstrap.sh --rules --ledger --tools --dry-run
```

## 安全边界

- `.gitignore` 默认拦截 `.env`、私钥、令牌、`mcp_config.json`、`hooks.json`、`会话记录/` 与 `个人档案*`。
- `manifests/mcp.template.json` 仅保留占位符，必须由用户在本机手动填入真实参数或令牌，严禁回传至本仓库。
