# agent-dev-bootstrap

个人跨设备开发环境迁移手册：用于新机初始化、常用 Agent 全局规则同步、开发工具清单还原与会话台账部署。仓库全脱敏，不含密钥、令牌、私人台账或个人档案。

---

## 新机启动入口

```mermaid
flowchart LR
    A["粘贴提示词或链接"] --> B["只读探测本机环境"]
    B --> C["弹出提问框确认模块与冲突"]
    C --> D["预览并执行恢复"]
    D --> E["端到端校验与汇报"]
```

### 方式一：直接发给 Agent

适用于支持联网或读取 GitHub 的 Agent。直接复制以下整段发送，避免仅发裸链接时部分 Agent 不主动读取 `BOOTSTRAP.md`：

```text
请读取 https://github.com/wenyonghan/agent-dev-bootstrap 中的 BOOTSTRAP.md，按其中流程只读探测本机环境，再弹出提问框让我勾选需要恢复的模块与冲突处理方式，确认后再执行并自检。
```

### 方式二：先克隆再启动或预览

适用于离线、受限环境，或想先手动核对再执行的情况：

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

克隆完成后，直接让 Agent 读取本地 `BOOTSTRAP.md` 继续执行交互式确认与正式落盘。

---

## 常用 Agent 路径与状态

| Agent | 状态 | 全局规则路径 | 说明 |
| --- | --- | --- | --- |
| `agy` | 常用 | `~/.gemini/AGENTS.md` | App、CLI、IDE 扩展通用，无需 frontmatter，上限 24,000 字节 |
| `codex` | 常用 | `~/.codex/AGENTS.md` | 仅同步规则文件，不复制登录态与会话库 |
| `dsh` | 常用 | `~/.dsh/AGENTS.md` | 仅同步规则文件，不复制凭据与设备配置 |
| `vscode` | 常用 | 复用 `~/.gemini/AGENTS.md` | 安装 `google.google-antigravity` 扩展后直接共用，不重复写入 |
| 其他工具 | 等待探索 | 视工具而定 | 暂未纳入默认目标，后续按需实测补充 |

完整声明见 `manifests/agents.json`。

---

## 恢复模块速览

| 模块 | 来源文件 | 覆盖内容 |
| --- | --- | --- |
| 全局执行准则 | `AGENTS.md` | 纯净八章规则正文；Linux/macOS 部署时由 `bootstrap.sh` 自动将第七节切换为 Bash 调用片段 |
| 会话台账脚本 | `scripts/log-turn.ps1`、`scripts/log-turn.sh` | 校验必填 5 段、最多 5 行，拦截邮箱、手机号、登录账号、密码、令牌与私钥；仅写入 `会话记录/` |
| Agent 声明清单 | `manifests/agents.json` | 4 个常用 Agent 的规则路径与其余“等待探索”候选项 |
| 常用开发工具 | `manifests/tools.json` | 默认项：`git`、`gh`、`node`、`pnpm`、`python`、`uv`；可选项：`docker`、`ffmpeg`、`code`、`agy` |
| 插件与技能来源 | `manifests/antigravity-plugins.json` | `agy-fast`、`antigravity-pulse`、`chrome-devtools-plugin`、`gemini-api`、`modern-web-guidance-plugin` 及 `officecli` 技能 |
| MCP 配置模板 | `manifests/mcp.template.json` | `magpie`、`officecli`、`windows-mcp` 的脱敏结构与占位符 |

---

## 全局规则摘要

以下为 `AGENTS.md` 八章核心约束，便于在 GitHub 网页快速回看：

| 章节 | 核心要求 |
| --- | --- |
| 一、沟通与开工原则 | 结论先行；非平凡任务开工前必弹提问框一次性问清；以平和、理性、批判语气沟通，默认先质疑前提并直白反驳，禁止迎合，坚持后再执行 |
| 二、执行与容错调度 | 复用优先；读并行、写串行；同一路径连续失败 2 次立即熔断换方案；人工操作即时暂停；长任务放后台 |
| 三、编码、验证与测试规范 | 最小改动与整洁分类；关键假设先做隔离 PoC；专项验收阶段先只标记并登记 `BUGS.md` 再统一修复；改完必做端到端试运行 |
| 四、交付与临时产物管理 | 交付物直达并给路径；及时清理临时产物；未经确认不私自备份，未指定路径产物放当前对话目录 |
| 五、破坏性操作红线 | 不可逆或高危操作前逐次用一句话说明动作、影响范围与后果，获同意后执行；结束后回读核验并报告“已验证” |
| 六、禁止小字注释与直角引号 | 视觉排版产出只保留主标题与正常字号正文；正式产出物一律禁用直角引号与双直角引号，改用中文弯引号“”或书名号 |
| 七、会话台账记录 | 任务收尾在台账脚本存在时写入 5 行五段摘要，可记公开平台身份或昵称，严禁凭据与隐私信息，只写 `会话记录/` |
| 八、开发环境迁移仓库 | 跨设备迁移时以本仓库 `BOOTSTRAP.md` 为入口，先探测再弹窗确认后恢复与自检 |

---

## 目录结构

```text
agent-dev-bootstrap/
├── .gitattributes                   # 锁定脚本、Markdown 与 JSON 为 LF 换行
├── .gitignore                       # 拦截凭据、会话记录、个人档案与备份文件
├── AGENTS.md                        # 纯净全局执行准则正文
├── BOOTSTRAP.md                     # 给 Agent 执行的迁移与恢复协议
├── README.md                        # 个人跨设备迁移与维护手册
├── manifests/
│   ├── agents.json                  # 常用 Agent 与全局规则路径清单
│   ├── tools.json                   # 常用开发工具声明式清单
│   ├── antigravity-plugins.json     # Antigravity 插件与技能公开来源
│   └── mcp.template.json            # 脱敏 MCP 配置模板（仅占位符）
└── scripts/
    ├── bootstrap.ps1                # Windows 恢复脚本（支持 -DryRun）
    ├── bootstrap.sh                 # macOS / Linux 恢复脚本（支持 --dry-run）
    ├── log-turn.ps1                 # Windows 会话台账脚本（UTF-8 with BOM）
    └── log-turn.sh                  # macOS / Linux 会话台账脚本（UTF-8 LF）
```

---

## 多机同步与维护

1. **先改仓库再同步本机**：规则、清单或脚本需要变更时，先在本地仓库克隆目录修改，再同步覆盖本机 `~/.gemini/AGENTS.md`、`~/.codex/AGENTS.md`、`~/.dsh/AGENTS.md` 与台账脚本。
2. **提交前必查**：确认无敏感信息、无本机硬编码路径、无直角引号残留，且 `AGENTS.md` 体积低于 24,000 字节。
3. **推送与拉取**：推送至 `main` 分支；其他设备执行 `git pull` 后，对照变更重新运行预览与同步脚本即可对齐。

---

## 安全边界与已知坑位

### 安全边界

- `.gitignore` 默认拦截 `.env`、私钥、令牌、`mcp_config.json`、`hooks.json`、`会话记录/`、`个人档案*` 与备份文件。
- `manifests/mcp.template.json` 仅保留占位符，真实地址、命令路径或令牌只能在本机手动填写，严禁提交回仓库。
- 不要复制 `.codex/auth.json`、`.dsh/.credentials.yaml` 或任何工具的本地会话数据库。

### 已知坑位

- **PowerShell 5.1 编码与引号**：含中文的 `.ps1` 文件必须保存为 UTF-8 with BOM；双引号字符串会把中文弯引号误判为字符串边界，传参请用单引号或英文引号。
- **Git Bash 命中 `python3` 占位符**：Windows 下直接调用 `python3` 可能触发应用商店占位符（退出码 `49`），`bootstrap.sh` 已通过探测可用 `python3`/`python` 规避。
- **Windows 换行符转换**：全局 `core.autocrlf=true` 可能把 `.sh` 转为 CRLF，已通过 `.gitattributes` 锁定 `.sh`、`.md`、`.json`、`.ps1` 为 LF。
- **BSD/GNU `grep` 模式前缀**：`log-turn.sh` 对匹配正则使用 `-e` 参数，避免 `-----BEGIN` 私钥特征被误解析为选项。
- **单文件大小预算**：Antigravity 单条规则文件上限为 24,000 字节，扩充 `AGENTS.md` 时需控制体积（当前约 6.6 KB）。
