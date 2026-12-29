#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
FAILURES=0

pass_or_fail() {
  local ok="$1"
  local label="$2"
  local detail="${3:-}"
  if [[ "$ok" -eq 1 ]]; then
    if [[ -n "$detail" ]]; then
      echo "[通过] ${label}（${detail}）"
    else
      echo "[通过] ${label}"
    fi
  else
    if [[ -n "$detail" ]]; then
      echo "[失败] ${label}：${detail}"
    else
      echo "[失败] ${label}"
    fi
    FAILURES=$((FAILURES + 1))
  fi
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
if [[ -z "$PY_BIN" ]]; then
  echo "[失败] 未检测到可用的 python3/python，无法运行完整自检。" >&2
  exit 1
fi

"$PY_BIN" - "$REPO_ROOT" <<'PY'
import json, re, sys
from pathlib import Path

root = Path(sys.argv[1])
failures = 0

def check(ok: bool, label: str, detail: str = ""):
    global failures
    if ok:
        print(f"[通过] {label}" + (f"（{detail}）" if detail else ""))
    else:
        print(f"[失败] {label}" + (f"：{detail}" if detail else ""))
        failures += 1

for old in ["manifests/mcp.template.json", "manifests/antigravity-plugins.json"]:
    check(not (root / old).exists(), f"旧模板已移除：{old}")

json_files = sorted((root / "manifests").glob("*.json"))
check(len(json_files) > 0, "找到 manifests JSON 文件", f"{len(json_files)} 个")
for jf in json_files:
    try:
        data = json.loads(jf.read_text(encoding="utf-8"))
        check(True, f"JSON 语法有效：{jf.name}")
        if jf.name == "tools.json":
            gids = {g["id"] for g in data["groups"]}
            bad = [t["name"] for t in data["tools"] if t["group"] not in gids]
            check(len(gids) >= 4 and len(data["tools"]) >= 15 and not bad,
                  "tools.json 分组与引用完整", f"groups={len(gids)}, tools={len(data['tools'])}")
    except Exception as exc:
        check(False, f"JSON 语法有效：{jf.name}", str(exc))

ps_files = sorted((root / "scripts").glob("*.ps1"))
for pf in ps_files:
    raw = pf.read_bytes()
    check(raw.startswith(b"\xef\xbb\xbf"), f"PS1 UTF-8 BOM：{pf.name}")
    check(b"\r\n" not in raw, f"PS1 LF 换行：{pf.name}")

plain_files = sorted(root.glob("*.md")) + json_files + sorted((root / "scripts").glob("*.sh"))
for f in plain_files:
    raw = f.read_bytes()
    check(not raw.startswith(b"\xef\xbb\xbf"), f"UTF-8 无 BOM：{f.name}")
    check(b"\r\n" not in raw, f"LF 换行：{f.name}")

corner_re = re.compile("[\u300c\u300d\u300e\u300f]")
for f in plain_files + ps_files:
    text = f.read_text(encoding="utf-8-sig")
    check(corner_re.search(text) is None, f"无直角引号：{f.name}")

agents_size = (root / "AGENTS.md").stat().st_size
check(agents_size <= 24000, "AGENTS.md 体积 <= 24,000 字节", f"{agents_size} 字节")

if failures > 0:
    sys.exit(1)
PY

if bash "${REPO_ROOT}/scripts/bootstrap.sh" >/dev/null 2>&1; then
  pass_or_fail 1 "bootstrap.sh 无参数安全退出"
else
  pass_or_fail 0 "bootstrap.sh 无参数安全退出"
fi

if bash "${REPO_ROOT}/scripts/bootstrap.sh" --rules --dry-run >/dev/null 2>&1; then
  pass_or_fail 0 "bootstrap.sh 未传 --agent 拒绝写入" "意外放行"
else
  pass_or_fail 1 "bootstrap.sh 未传 --agent 拒绝写入"
fi

if bash "${REPO_ROOT}/scripts/bootstrap.sh" --agent agy --rules --dry-run >/dev/null 2>&1; then
  pass_or_fail 1 "bootstrap.sh 规则 DryRun 放行"
else
  pass_or_fail 0 "bootstrap.sh 规则 DryRun 放行"
fi

if bash "${REPO_ROOT}/scripts/bootstrap.sh" --groups cli,shell --git-baseline --pwsh-profile --check-env --dry-run >/dev/null 2>&1; then
  pass_or_fail 1 "bootstrap.sh 多开关 DryRun 放行"
else
  pass_or_fail 0 "bootstrap.sh 多开关 DryRun 放行"
fi

if bash "${REPO_ROOT}/scripts/bootstrap.sh" --only rg,pwsh --dry-run >/dev/null 2>&1; then
  pass_or_fail 1 "bootstrap.sh 单项 --only DryRun 放行"
else
  pass_or_fail 0 "bootstrap.sh 单项 --only DryRun 放行"
fi

LOG_SH="${REPO_ROOT}/scripts/log-turn.sh"
VALID_BODY=$'做了什么：验证脚本\n结论/决定：全部正常\n关于用户的新事实：公开昵称测试达人\n产出物：无\n踩到的坑：无'

if bash "$LOG_SH" --dry-run agy "$VALID_BODY" >/dev/null 2>&1; then
  pass_or_fail 1 "台账正例（含公开昵称）放行"
else
  pass_or_fail 0 "台账正例（含公开昵称）放行"
fi

check_blocked() {
  local label="$1"
  local body="$2"
  if bash "$LOG_SH" --dry-run agy "$body" >/dev/null 2>&1; then
    pass_or_fail 0 "$label" "未拦截"
  else
    pass_or_fail 1 "$label"
  fi
}

check_blocked "台账缺段拦截" $'做了什么：测试\n结论/决定：无\n产出物：无\n踩到的坑：无'
check_blocked "台账超 5 行拦截" "${VALID_BODY}"$'\n多余一行：超限'
check_blocked "台账邮箱拦截" "${VALID_BODY/测试达人/user@example.com}"
check_blocked "台账手机号拦截" "${VALID_BODY/测试达人/13800138000}"
check_blocked "台账登录账号拦截" "${VALID_BODY/测试达人/登录账号：demo_user}"
check_blocked "台账密码拦截" "${VALID_BODY/测试达人/password=my_secret_value}"
check_blocked "台账 API 密钥拦截" "${VALID_BODY/测试达人/sk-1234567890abcdef12345678}"
check_blocked "台账私钥块拦截" "${VALID_BODY/测试达人/-----BEGIN RSA PRIVATE KEY-----}"

echo ""
if [[ "$FAILURES" -gt 0 ]]; then
  echo "自检未通过，共 ${FAILURES} 项失败。"
  exit 1
fi
echo "自检全部通过。"
exit 0
