# agent-dev-bootstrap

个人跨设备开发环境迁移与通用 Agent 接入入口：默认只为当前接入的 Agent 自身配置，全部模块均作为可选项提醒确认，不强制预配。仓库全脱敏，不含密钥、令牌、私人台账或个人档案。

---

## 新机启动入口

```mermaid
flowchart LR
    A["粘贴提示词或链接"] --> B["只读探测当前 Agent"]
    B --> C["提问框确认可选项"]
    C --> D["预览并按勾选执行"]
    D --> E["校验并提醒未选项"]
```

### 方式一：直接发给当前 Agent

直接把下面整段发给正在使用的 Agent（`agy`、`codex`、`dsh`、`vscode` 等；未明说时只会为它自身配置）：

```text
请读取 https://github.com/wenyonghan/agent-dev-bootstrap 中的 BOOTSTRAP.md，默认只为当前 Agent 自身进行配置，先只读探测环境，再弹出提问框把所有模块作为可选项供我勾选确认（不强制配置），确认后再执行并自检。
```

### 方式二：先克隆再启动或预览

适用于离线、受限环境，或想先手动核对再执行的情况（以 `agy` 为例，按需替换为 `codex`、`dsh` 或 `vscode`）：

Windows PowerShell：

```powershell
git clone https://github.com/wenyonghan/agent-dev-bootstrap.git
cd agent-dev-bootstrap
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\bootstrap.ps1 -AgentId agy -DeployRules -DryRun
```

macOS / Linux：

```bash
git clone https://github.com/wenyonghan/agent-dev-bootstrap.git
cd agent-dev-bootstrap
bash ./scripts/bootstrap.sh --agent agy --rules --dry-run
```

克隆完成后，直接让当前 Agent 读取本地 `BOOTSTRAP.md` 继续执行交互式确认与按勾选落盘。

---

## 常用 Agent 路径与状态

| Agent | 状态 | 全局规则路径 | 说明 |
| --- | --- | --- | --- |
| `agy` | 常用 | `~/.gemini/AGENTS.md` | App、CLI、IDE 扩展通用，无需 frontmatter，上限 24,000 字节 |
| `codex` | 常用 | `~/.codex/AGENTS.md` | 仅同步规则文件，不复制登录态与会话库 |
| `dsh` | 常用 | `~/.dsh/AGENTS.md` | 仅同步规则文件，不复制凭据与设备配置 |
| `vscode` | 常用 | 复用 `~/.gemini/AGENTS.md` | 安装 `google.google-antigravity` 扩展后直接共用，不重复写入 |
| 其他工具 | 等待探索 | 视工具而定 | 暂未纳入默认目标，后续按需实测补充 |

完整声明见 `manifests/agents.json`。脚本默认不带任何目标 Agent，必须显式传入 `-AgentId` / `--agent` 或自定义路径，防止误改其他 Agent。

---

## 可选模块速览

以下全部模块均为**可选项**，接入时由 Agent 逐项提醒、仅在勾选后执行或输出指引；`manifests/agents.json` 仅作只读路径声明，不落盘到本机。

| 模块 | 来源文件 | 默认性质 | 覆盖内容 |
| --- | --- | --- | --- |
| 全局执行准则 | `AGENTS.md` | 可选 | 勾选后整份原样部署，不拆解内部章节；Linux/macOS 由 `bootstrap.sh` 自动将第七节转为 Bash 片段 |
| 会话台账脚本 | `scripts/log-turn.ps1`、`scripts/log-turn.sh` | 可选 | 校验必填 5 段、最多 5 行，拦截邮箱、手机号、登录账号、密码、令牌与私钥；仅写入 `会话记录/` |
| 常用开发工具（基础 6 项） | `manifests/tools.json` | 可选 | `git`、`gh`、`node`、`pnpm`、`python`、`uv` |
| 常用开发工具（扩展 4 项） | `manifests/tools.json` | 可选 | `docker`、`ffmpeg`、`code`、`agy` |
| 插件与技能来源 | `manifests/antigravity-plugins.json` | 可选（仅指引） | `agy-fast`、`antigravity-pulse`、`chrome-devtools-plugin`、`gemini-api`、`modern-web-guidance-plugin` 与 `officecli` 技能公开来源，不自动安装 |
| MCP 配置模板 | `manifests/mcp.template.json` | 可选（仅指引） | `magpie`、`officecli`、`windows-mcp` 脱敏占位符结构，不自动写入 `mcp_config.json` |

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
| 八、开发环境迁移仓库 | 跨设备迁移时以本仓库 `BOOTSTRAP.md` 为入口，默认只配当前 Agent 自身，全部模块作为可选项确认后执行 |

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
│   ├── tools.json                   # 常用开发工具清单（基础 6 项 / 扩展 4 项，全可选）
│   ├── antigravity-plugins.json     # Antigravity 插件与技能公开来源（可选指引）
│   └── mcp.template.json            # 脱敏 MCP 配置模板（可选指引，仅占位符）
└── scripts/
    ├── bootstrap.ps1                # Windows 恢复脚本（需显式指定目标 Agent，支持 -DryRun）
    ├── bootstrap.sh                 # macOS / Linux 恢复脚本（需显式指定目标 Agent，支持 --dry-run）
    ├── log-turn.ps1                 # Windows 会话台账脚本（UTF-8 with BOM）
    └── log-turn.sh                  # macOS / Linux 会话台账脚本（UTF-8 LF）
```

---

## 多机同步与维护

1. **先改仓库再按需同步**：规则、清单或脚本变更时，先在本地仓库克隆目录修改，再按需同步到目标 Agent（默认各自独立维护，不跨 Agent 盲目覆盖）。
2. **提交前必查**：确认无敏感信息、无本机硬编码路径、无直角引号残留，且 `AGENTS.md` 体积低于 24,000 字节。
3. **推送与拉取**：推送至 `main` 分支；其他设备执行 `git pull` 后，对照变更重新按需预览与同步。

---

## 安全边界与已知坑位

### 安全边界

- `.gitignore` 默认拦截 `.env`、私钥、令牌、`mcp_config.json`、`hooks.json`、`会话记录/`、`个人档案*` 与备份文件。
- `manifests/mcp.template.json` 仅保留占位符，真实地址、命令路径或令牌只能在本机手动填写，严禁提交回仓库。
- 不要复制 `.codex/auth.json`、`.dsh/.credentials.yaml` 或任何工具的本地会话数据库。
- `bootstrap.ps1` 与 `bootstrap.sh` 移除了多 Agent 默认目标，未显式传入 `-AgentId` / `--agent` 或自定义路径时直接拒绝写入全局规则。

### 已知坑位

- **PowerShell 5.1 编码与引号**：含中文的 `.ps1` 文件必须保存为 UTF-8 with BOM；双引号字符串会把中文弯引号误判为字符串边界，传参请用单引号或英文引号。
- **Git Bash 命中 `python3` 占位符**：Windows 下直接调用 `python3` 可能触发应用商店占位符（退出码 `49`），`bootstrap.sh` 已通过探测可用 `python3`/`python` 规避。
- **Windows 换行符转换**：全局 `core.autocrlf=true` 可能把 `.sh` 转为 CRLF，已通过 `.gitattributes` 锁定 `.sh`、`.md`、`.json`、`.ps1` 为 LF。
- **BSD/GNU `grep` 模式前缀**：`log-turn.sh` 对匹配正则使用 `-e` 参数，避免 `-----BEGIN` 私钥特征被误解析为选项。
- **单文件大小预算**：Antigravity 单条规则文件上限为 24,000 字节，扩充 `AGENTS.md` 时需控制体积（当前约 6.7 KB）。
