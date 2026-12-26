#!/usr/bin/env bash
set -euo pipefail

DEPLOY_RULES=0
DEPLOY_LEDGER=0
INSTALL_TOOLS=0
INCLUDE_OPTIONAL=0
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

if [[ "$DEPLOY_RULES" -eq 0 && "$DEPLOY_LEDGER" -eq 0 && "$INSTALL_TOOLS" -eq 0 ]]; then
  echo "未指定任何可选模块，未修改本机文件。"
  echo "可选模块：--rules（需配合 --agent 或 --target）、--ledger、--tools（可加 --include-optional 安装扩展 4 项）、--dry-run。"
  echo "另提供可选参考清单（仅提醒不自动应用）：manifests/antigravity-plugins.json、manifests/mcp.template.json。"
  echo "示例：bash ./scripts/bootstrap.sh --agent agy --rules --dry-run"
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

if [[ "$INSTALL_TOOLS" -eq 1 ]]; then
  if [[ -z "$PY_BIN" ]]; then
    echo "[跳过] 需要可用的 python3/python 解析 manifests/tools.json" >&2
    exit 0
  fi
  "$PY_BIN" - "$TOOLS_JSON" "$INCLUDE_OPTIONAL" "$DRY_RUN" <<'PY'
import json, platform, shutil, subprocess, sys
from pathlib import Path

manifest = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
include_opt = sys.argv[2] == "1"
dry_run = sys.argv[3] == "1"
is_mac = platform.system() == "Darwin"
has_brew = shutil.which("brew") is not None
has_apt = shutil.which("apt-get") is not None

for tool in manifest["tools"]:
    name = tool["name"]
    if tool.get("optional") and not include_opt:
        print(f"[跳过] 扩展组工具（需传 --include-optional）：{name}")
        continue
    if shutil.which(tool["check"]):
        print(f"[已装] {name}")
        continue
    if tool.get("manual"):
        print(f"[手动] {name}：{tool['manual']}")
        continue
    cmd = None
    if is_mac and has_brew:
        if tool.get("brew_cask"):
            cmd = ["brew", "install", "--cask", tool["brew_cask"]]
        elif tool.get("brew"):
            cmd = ["brew", "install", tool["brew"]]
    elif not is_mac and has_apt and tool.get("apt"):
        cmd = ["sudo", "apt-get", "install", "-y", tool["apt"]]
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
