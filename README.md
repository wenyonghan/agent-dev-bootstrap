# agent-dev-bootstrap

个人跨设备开发环境迁移与 Agent 接入入口：默认只为当前 Agent 自身配置，全部模块均为可选项，仓库全脱敏。

## 启动方式

直接把下面整段发给当前 Agent（`agy`、`codex`、`dsh`、`vscode` 等）：

```text
请读取 https://github.com/wenyonghan/agent-dev-bootstrap 中的 BOOTSTRAP.md，默认只为当前 Agent 自身进行配置，先只读探测环境，再弹出提问框把所有模块作为可选项供我勾选确认（不强制配置），确认后再执行并自检。
```

```mermaid
flowchart LR
    A["发送提示词"] --> B["只读探测当前 Agent"]
    B --> C["提问框确认可选项"]
    C --> D["预览并按勾选执行"]
    D --> E["自检并收尾"]
```

离线或无法直连 GitHub 时，先克隆本仓库再让 Agent 读取本地 `BOOTSTRAP.md`。

## 常用 Agent 与可选模块

| 范围 | 内容 | 详情入口 |
| --- | --- | --- |
| 常用 Agent | `agy`、`codex`、`dsh`、`vscode`（复用 `~/.gemini/AGENTS.md`） | `manifests/agents.json` |
| 规则与台账 | 全局准则 `AGENTS.md`、会话台账脚本 `log-turn` | `AGENTS.md`、`scripts/` |
| 开发工具 | `base`（6）、`cli`（5）、`shell`（4）、`extended`（4），支持按组或单项 | `manifests/tools.json` |
| 环境与检查 | Git 基线、轻量 `pwsh` Profile、VS Code / WT 默认终端、只读环境检查 | `BOOTSTRAP.md` |

## 目录结构

```text
agent-dev-bootstrap/
├── AGENTS.md           # 全局执行准则正文（当前 6.9 KB，上限 24 KB）
├── BOOTSTRAP.md        # Agent 迁移与恢复协议
├── TROUBLESHOOTING.md  # 安全边界、商店别名与排查手册
├── manifests/          # agents.json 与 tools.json
└── scripts/            # bootstrap / log-turn / verify（.ps1 与 .sh）
```

## 文档导航与维护

规则全文见 [AGENTS.md](AGENTS.md)，执行协议见 [BOOTSTRAP.md](BOOTSTRAP.md)，安全边界与常见坑位见 [TROUBLESHOOTING.md](TROUBLESHOOTING.md)；多机改动先改本仓库再按需同步，提交前运行 `scripts/verify.ps1` 或 `scripts/verify.sh`。
