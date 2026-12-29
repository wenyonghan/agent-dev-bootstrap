#!/usr/bin/env bash
set -euo pipefail

DEPLOY_RULES=0
DEPLOY_LEDGER=0
INSTALL_TOOLS=0
INCLUDE_OPTIONAL=0
TOOL_GROUPS=""
TOOL_NAMES=""
CONFIG_GIT_BASELINE=0
CONFIG_PWSH_PROFILE=0
ENABLE_STARSHIP=0
CHECK_ENV=0
DRY_RUN=0
CONFLICT_MODE="skip"
LEDGER_DIR="${HOME}/Projects/Agent会话台账"
AGENT_IDS=()
TARGETS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --rules) DEPLOY_RULES=1; shift ;;
    --ledger) DEPLOY_LEDGER=1; shift ;;
    --tools) INSTALL_TOOLS=1; shift ;;
    --include-optional) INCLUDE_OPTIONAL=1; shift ;;
    --groups) TOOL_GROUPS="$2"; shift 2 ;;
    --only) TOOL_NAMES="$2"; shift 2 ;;
    --git-baseline) CONFIG_GIT_BASELINE=1; shift ;;
    --pwsh-profile) CONFIG_PWSH_PROFILE=1; shift ;;
    --enable-starship) ENABLE_STARSHIP=1; shift ;;
    --check-env) CHECK_ENV=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --conflict) CONFLICT_MODE="$2"; shift 2 ;;
    --ledger-dir) LEDGER_DIR="$2"; shift 2 ;;
    --agent) AGENT_IDS+=("$2"); shift 2 ;;
    --target) TARGETS+=("$2"); shift 2 ;;
    *)
      echo "未知参数：$1" >&2
      exit 1
      ;;
  esac
done

if [[ "$CONFLICT_MODE" != "skip" && "$CONFLICT_MODE" != "backup-overwrite" && "$CONFLICT_MODE" != "append" ]]; then
  echo "不支持的 --conflict 模式：$CONFLICT_MODE（可选：skip / backup-overwrite / append）" >&2
  exit 1
fi

if [[ "$DEPLOY_RULES" -eq 0 && "$DEPLOY_LEDGER" -eq 0 && "$INSTALL_TOOLS" -eq 0 && -z "$TOOL_GROUPS" && -z "$TOOL_NAMES" && "$CONFIG_GIT_BASELINE" -eq 0 && "$CONFIG_PWSH_PROFILE" -eq 0 && "$CHECK_ENV" -eq 0 ]]; then
  echo "未指定任何可选模块，未修改本机文件。"
  echo "可选模块："
  echo "  --rules（需配合 --agent agy|codex|dsh|vscode 或 --target）"
  echo "  --ledger（默认目录 \$HOME/Projects/Agent会话台账）"
  echo "  --groups base,cli,shell,extended 或 --only pwsh,ripgrep,...（兼容 --tools / --include-optional）"
  echo "  --git-baseline（core.autocrlf=input、core.quotepath=false）"
  echo "  --pwsh-profile（可选 --enable-starship，仅以标记区块幂等追加轻量 UTF-8 配置）"
  echo "  --check-env（只读检查 SSH 密钥、Git 身份、gh auth 状态等）"
  echo "  --dry-run（仅预览不落盘）"
  echo "示例：bash ./scripts/bootstrap.sh --groups cli,shell --check-env --dry-run"
  exit 0
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
RULES_SRC="${REPO_ROOT}/AGENTS.md"
LEDGER_SRC="${REPO_ROOT}/scripts/log-turn.sh"
TOOLS_JSON="${REPO_ROOT}/manifests/tools.json"

add_unique_target() {
  local candidate="$1"
  local existing
  for existing in "${RESOLVED_TARGETS[@]:-}"; do
    [[ "$existing" == "$candidate" ]] && return 0
  done
  RESOLVED_TARGETS+=("$candidate")
}

find_python() {
  local c
  for c in python3 python; do
    if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys' >/dev/null 2>&1; then
      printf '%s' "$c"
      return 0
    fi
  done
  return 1
}

PY_BIN="$(find_python || true)"

render_unix_rules() {
  local ledger_path="$1"
  "$PY_BIN" - "$RULES_SRC" "$ledger_path" <<'PY'
import re, sys
from pathlib import Path

src = Path(sys.argv[1]).read_text(encoding="utf-8")
ledger_dir = sys.argv[2]
bash_block = (
    f'每完成一个任务，或用户说“结束 / 就这样 / 存一下”时，在脚本 `{ledger_dir}/scripts/log-turn.sh` 存在时执行：\n\n'
    '```bash\n'
    f'bash "{ledger_dir}/scripts/log-turn.sh" "<Agent名>" "做了什么：<...>\n'
    '结论/决定：<...>\n'
    "关于用户的新事实：<...>（只写用户亲口说的：职业、公开平台身份或昵称、粉丝量、偏好、设备、作息；没有就写 '无'）\n"
    "产出物：<文件名 + 用途 + 路径>（没有就写 '无'）\n"
    '踩到的坑：<...>"\n'
    '```'
)
out, count = re.subn(
    r'每完成一个任务，或用户说“结束 / 就这样 / 存一下”时，在脚本 .*?```powershell\n.*?\n```',
    lambda _m: bash_block,
    src,
    count=1,
    flags=re.S,
)
if count != 1:
    sys.stderr.write("未能定位第七节 PowerShell 调用片段，保留原文本。\n")
    out = src
sys.stdout.write(out)
PY
}

if [[ "$DEPLOY_RULES" -eq 1 ]]; then
  RESOLVED_TARGETS=()
  for id in "${AGENT_IDS[@]:-}"; do
    [[ -z "$id" ]] && continue
    case "$id" in
      agy|vscode) add_unique_target "${HOME}/.gemini/AGENTS.md" ;;
      codex) add_unique_target "${HOME}/.codex/AGENTS.md" ;;
      dsh) add_unique_target "${HOME}/.dsh/AGENTS.md" ;;
      *)
        echo "不支持的 --agent 值：${id}（可选：agy / codex / dsh / vscode）" >&2
        exit 1
        ;;
    esac
  done
  for p in "${TARGETS[@]:-}"; do
    [[ -n "$p" ]] && add_unique_target "$p"
  done
  if [[ "${#RESOLVED_TARGETS[@]}" -eq 0 ]]; then
    echo "拒绝写入：未指定目标 Agent。默认只为当前 Agent 自身配置，请显式传入 --agent（agy/codex/dsh/vscode）或 --target。" >&2
    exit 1
  fi

  if [[ -n "$PY_BIN" ]]; then
    RULE_CONTENT="$(render_unix_rules "$LEDGER_DIR")"
  else
    echo "提示：未检测到可用 python3/python，将原样复制 AGENTS.md，请手动将第七节命令改为 Bash 版。" >&2
    RULE_CONTENT="$(cat "$RULES_SRC")"
  fi
  RULE_BYTES="$(printf '%s\n' "$RULE_CONTENT" | wc -c | tr -d ' ')"
  if [[ "$RULE_BYTES" -gt 24000 ]]; then
    echo "规则文件超过 24,000 字节上限（当前 ${RULE_BYTES} 字节）。" >&2
    exit 1
  fi

  for target in "${RESOLVED_TARGETS[@]}"; do
    exists=0
    [[ -f "$target" ]] && exists=1
    if [[ "$exists" -eq 1 && "$CONFLICT_MODE" == "skip" ]]; then
      echo "[跳过] 目标规则已存在（conflict=skip）：${target}"
      continue
    fi
    if [[ "$DRY_RUN" -eq 1 ]]; then
      if [[ "$exists" -eq 1 ]]; then
        echo "[DryRun] 按 ${CONFLICT_MODE} 更新全局规则（${RULE_BYTES} 字节）：${target}"
      else
        echo "[DryRun] 新建全局规则（${RULE_BYTES} 字节）：${target}"
      fi
      continue
    fi
    mkdir -p "$(dirname "$target")"
    if [[ "$exists" -eq 1 && "$CONFLICT_MODE" == "backup-overwrite" ]]; then
      bak="${target}.$(date '+%Y%m%d-%H%M%S').bak"
      cp -f "$target" "$bak"
      echo "[备份] 已备份原文件至：${bak}"
    fi
    if [[ "$exists" -eq 1 && "$CONFLICT_MODE" == "append" ]]; then
      printf '\n---\n\n%s\n' "$RULE_CONTENT" >> "$target"
      echo "[追加] 已追加规则至：${target}"
    else
      printf '%s\n' "$RULE_CONTENT" > "$target"
      echo "[写入] 已部署全局规则（${RULE_BYTES} 字节）：${target}"
    fi
  done
fi

if [[ "$DEPLOY_LEDGER" -eq 1 ]]; then
  dest_script="${LEDGER_DIR}/scripts/log-turn.sh"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[DryRun] 创建台账目录与脚本（UTF-8 LF + chmod +x）：${dest_script}"
  else
    mkdir -p "${LEDGER_DIR}/scripts" "${LEDGER_DIR}/会话记录"
    cp -f "$LEDGER_SRC" "$dest_script"
    chmod +x "$dest_script"
    echo "[写入] 已部署台账脚本：${dest_script}"
  fi
fi

if [[ "$INSTALL_TOOLS" -eq 1 || -n "$TOOL_GROUPS" || -n "$TOOL_NAMES" ]]; then
  if [[ -z "$PY_BIN" ]]; then
    echo "[跳过] 需要可用的 python3/python 解析 manifests/tools.json" >&2
    exit 1
  fi
  "$PY_BIN" - "$TOOLS_JSON" "$INSTALL_TOOLS" "$INCLUDE_OPTIONAL" "$TOOL_GROUPS" "$TOOL_NAMES" "$DRY_RUN" <<'PY'
import json, platform, shutil, subprocess, sys
from pathlib import Path

manifest = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
install_flag = sys.argv[2] == "1"
include_opt = sys.argv[3] == "1"
raw_groups = [x.strip().lower() for x in sys.argv[4].split(",") if x.strip()]
raw_names = [x.strip().lower() for x in sys.argv[5].split(",") if x.strip()]
dry_run = sys.argv[6] == "1"

valid_groups = {g["id"].lower() for g in manifest["groups"]}
for g in raw_groups:
    if g not in valid_groups:
        sys.stderr.write(f"不支持的工具分组：{g}（可选：{' / '.join(sorted(valid_groups))}）\n")
        sys.exit(1)

selected_groups = set(raw_groups)
if install_flag and not selected_groups and not raw_names:
    selected_groups.add("base")
    if include_opt:
        selected_groups.add("extended")
elif include_opt:
    selected_groups.add("extended")

req_names = set(raw_names)
matched = set()
selected_tools = []
for tool in manifest["tools"]:
    keys = {tool["name"].lower()}
    if tool.get("check"):
        keys.add(tool["check"].lower())
    if tool.get("checkAlt"):
        keys.add(tool["checkAlt"].lower())
    hits = keys & req_names
    if hits:
        matched |= hits
    if tool["group"].lower() in selected_groups or hits:
        selected_tools.append(tool)

missing_names = req_names - matched
if missing_names:
    sys.stderr.write(f"未知的 --only 值：{', '.join(sorted(missing_names))}（请对照 manifests/tools.json）\n")
    sys.exit(1)

sys_name = platform.system()
is_mac = sys_name == "Darwin"
is_win = sys_name.startswith("MINGW") or sys_name.startswith("MSYS") or sys_name.startswith("CYGWIN") or sys_name == "Windows"
has_brew = shutil.which("brew") is not None
has_apt = shutil.which("apt-get") is not None

def font_installed(match_text: str) -> bool:
    if is_mac:
        for d in [Path.home() / "Library/Fonts", Path("/Library/Fonts")]:
            if d.exists() and any(match_text.lower() in p.name.lower() and "nerd" in p.name.lower() for p in d.iterdir()):
                return True
        return False
    if shutil.which("fc-list"):
        out = subprocess.run(["fc-list"], capture_output=True, text=True)
        return match_text.lower() in out.stdout.lower() and "nerd" in out.stdout.lower()
    return False

for tool in selected_tools:
    name = tool["name"]
    if tool.get("platform") == "windows" and not is_win:
        print(f"[跳过] Windows 专属工具：{name}")
        continue
    if tool.get("fontMatch"):
        if font_installed(tool["fontMatch"]):
            print(f"[已装] {name}")
            continue
    else:
        found = shutil.which(tool["check"]) if tool.get("check") else None
        if not found and tool.get("checkAlt"):
            found = shutil.which(tool["checkAlt"])
        if found:
            print(f"[已装] {name}")
            continue
    if tool.get("manual"):
        print(f"[手动] {name}：{tool['manual']}")
        continue
    if not is_mac and not is_win and tool.get("manual_linux"):
        print(f"[手动] {name}：{tool['manual_linux']}")
        continue
    cmd = None
    if is_mac and has_brew:
        if tool.get("brew_cask"):
            cmd = ["brew", "install", "--cask", tool["brew_cask"]]
        elif tool.get("brew"):
            cmd = ["brew", "install", tool["brew"]]
    elif not is_mac and not is_win and has_apt and tool.get("apt"):
        cmd = ["sudo", "apt-get", "install", "-y", tool["apt"]]
    elif is_win and shutil.which("winget") and tool.get("winget"):
        cmd = ["winget", "install", "--id", tool["winget"], "-e", "--accept-source-agreements", "--accept-package-agreements"]
    if not cmd:
        print(f"[跳过] 当前系统无匹配的包管理器安装项：{name}")
        continue
    if dry_run:
        print(f"[DryRun] 将执行：{' '.join(cmd)}")
    else:
        print(f"[安装] 正在安装 {name}：{' '.join(cmd)}")
        subprocess.run(cmd, check=True)
PY
fi

if [[ "$CONFIG_GIT_BASELINE" -eq 1 ]]; then
  if ! command -v git >/dev/null 2>&1; then
    echo "[跳过] 未检测到 git，无法应用 Git 基线配置。"
  else
    for kv in "core.autocrlf=input" "core.quotepath=false"; do
      key="${kv%%=*}"
      val="${kv#*=}"
      cur="$(git config --global --get "$key" 2>/dev/null || true)"
      if [[ "$cur" == "$val" ]]; then
        echo "[已配] Git ${key}=${val}"
      elif [[ "$DRY_RUN" -eq 1 ]]; then
        echo "[DryRun] 设置 Git ${key}=${val}（当前：${cur:-未设置}）"
      else
        git config --global "$key" "$val"
        echo "[写入] Git ${key}=${val}"
      fi
    done
  fi
fi

if [[ "$CONFIG_PWSH_PROFILE" -eq 1 ]]; then
  if ! command -v pwsh >/dev/null 2>&1; then
    echo "[跳过] 未检测到 pwsh，无法配置 PowerShell Profile。"
  else
    PROFILE_PATH="$(pwsh -NoProfile -Command '$PROFILE.CurrentUserCurrentHost' 2>/dev/null | tr -d '\r' | head -n 1 || true)"
    if [[ -z "$PROFILE_PATH" ]]; then
      PROFILE_PATH="${HOME}/.config/powershell/Microsoft.PowerShell_profile.ps1"
    fi
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "[DryRun] 幂等更新/追加 PowerShell Profile 标记区块（Starship=${ENABLE_STARSHIP}）：${PROFILE_PATH}"
    else
      if [[ -z "$PY_BIN" ]]; then
        echo "[跳过] 需要可用的 python3/python 安全更新 Profile 标记区块。" >&2
      else
        "$PY_BIN" - "$PROFILE_PATH" "$ENABLE_STARSHIP" <<'PY'
import re, sys
from pathlib import Path

profile = Path(sys.argv[1])
enable_starship = sys.argv[2] == "1"
lines = [
    "# >>> agent-dev-bootstrap >>>",
    "[Console]::InputEncoding = [System.Text.UTF8Encoding]::new($false)",
    "[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)",
    "$OutputEncoding = [System.Text.UTF8Encoding]::new($false)",
]
if enable_starship:
    lines.extend([
        "if (Get-Command starship -ErrorAction SilentlyContinue) {",
        "    Invoke-Expression (& starship init powershell)",
        "}",
    ])
lines.append("# <<< agent-dev-bootstrap <<<")
block = "\n".join(lines)

profile.parent.mkdir(parents=True, exist_ok=True)
pattern = re.compile(r"# >>> agent-dev-bootstrap >>>.*?# <<< agent-dev-bootstrap <<<", re.S)
if profile.exists():
    orig = profile.read_text(encoding="utf-8")
    if pattern.search(orig):
        updated = pattern.sub(lambda _m: block, orig, count=1)
    else:
        sep = "\n\n" if orig and not orig.endswith("\n") else ("\n" if orig else "")
        updated = orig + sep + block + "\n"
else:
    updated = block + "\n"
profile.write_text(updated, encoding="utf-8")
print(f"[写入] 已更新 PowerShell Profile 标记区块：{profile}")
PY
      fi
    fi
  fi
fi

if [[ "$CHECK_ENV" -eq 1 ]]; then
  echo "--- 只读环境与身份检查（已脱敏） ---"
  if command -v pwsh >/dev/null 2>&1; then
    echo "[状态] pwsh：可用（$(command -v pwsh)）"
  else
    echo "[状态] pwsh：未安装"
  fi
  ssh_found=0
  for k in id_ed25519 id_rsa id_ecdsa; do
    if [[ -f "${HOME}/.ssh/${k}" ]]; then
      ssh_found=1
      break
    fi
  done
  if [[ "$ssh_found" -eq 1 ]]; then
    echo "[状态] SSH 私钥文件：已发现（未读取内容）"
  else
    echo "[状态] SSH 私钥文件：未发现（如需使用请手动生成）"
  fi
  if command -v git >/dev/null 2>&1; then
    git config --global --get user.name >/dev/null 2>&1 && echo "[状态] Git user.name：已配置" || echo "[状态] Git user.name：未配置"
    git config --global --get user.email >/dev/null 2>&1 && echo "[状态] Git user.email：已配置" || echo "[状态] Git user.email：未配置"
    ac="$(git config --global --get core.autocrlf 2>/dev/null || true)"
    qp="$(git config --global --get core.quotepath 2>/dev/null || true)"
    echo "[状态] Git 基线：autocrlf=${ac:-未设}, quotepath=${qp:-未设}"
  else
    echo "[状态] Git：未安装"
  fi
  if command -v gh >/dev/null 2>&1; then
    if gh auth status >/dev/null 2>&1; then
      echo "[状态] gh auth：已登录"
    else
      echo "[状态] gh auth：未登录"
    fi
  else
    echo "[状态] gh：未安装"
  fi
fi
