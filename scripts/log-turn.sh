#!/usr/bin/env bash
set -euo pipefail

DRY_RUN=0
ARGS=()
for arg in "$@"; do
  if [[ "$arg" == "--dry-run" ]]; then
    DRY_RUN=1
  else
    ARGS+=("$arg")
  fi
done

if [[ "${#ARGS[@]}" -ne 2 || -z "${ARGS[0]}" || -z "${ARGS[1]}" ]]; then
  echo "用法：log-turn.sh [--dry-run] <Agent名> <五段内容>" >&2
  exit 1
fi

AGENT="${ARGS[0]}"
CONTENT="$(printf '%s' "${ARGS[1]}" | tr -d '\r')"

LINE_COUNT="$(printf '%s\n' "$CONTENT" | awk 'NF { c++ } END { print c + 0 }')"
if [[ "$LINE_COUNT" -gt 5 ]]; then
  echo "拦截：会话记录超过 5 行（当前 ${LINE_COUNT} 行）。请精简至 5 行以内。" >&2
  exit 1
fi

REQUIRED_SECTIONS=("做了什么" "结论/决定" "关于用户的新事实" "产出物" "踩到的坑")
MISSING=()
for section in "${REQUIRED_SECTIONS[@]}"; do
  if ! printf '%s\n' "$CONTENT" | grep -Eq "^[[:space:]]*${section}[[:space:]]*(:|：)"; then
    MISSING+=("$section")
  fi
done

if [[ "${#MISSING[@]}" -gt 0 ]]; then
  echo "拦截：缺少必填段落：${MISSING[*]}。没有内容请填 '无'。" >&2
  exit 1
fi

check_block() {
  local name="$1"
  local pattern="$2"
  local flags="${3:-}"
  if printf '%s\n' "$CONTENT" | grep -E${flags}q -e "$pattern"; then
    echo "拦截：检测到疑似敏感信息（${name}）。严禁写入登录账号、手机号、邮箱、密码、token 和密钥。" >&2
    exit 1
  fi
}

check_block "电子邮箱" '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "i"
check_block "手机号" '(^|[^0-9])1[3-9][0-9]{9}([^0-9]|$)' ""
check_block "登录账号/凭据标签" '(登录账号|登陆账号|用户名|账户名|登录邮箱|密码|口令|密钥|私钥|password|passwd|pwd|api[_-]?key|access[_-]?key|secret[_-]?key|client[_-]?secret|access[_-]?token|refresh[_-]?token|id[_-]?token|auth[_-]?token|token)[[:space:]]*(:|=|：)[[:space:]]*[^[:space:]]+' "i"
check_block "Bearer 令牌" '(^|[^A-Za-z0-9_])bearer[[:space:]]+[A-Za-z0-9._+/=-]{8,}' "i"
check_block "私钥块" '-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----' ""
check_block "API 密钥格式" '(^|[^A-Za-z0-9_])(sk-[A-Za-z0-9_-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|AIza[0-9A-Za-z_-]{20,}|AKIA[0-9A-Z]{16})([^A-Za-z0-9_]|$)' ""
check_block "JWT 令牌" '(^|[^A-Za-z0-9_])eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{5,}' ""

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LEDGER_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
RECORDS_DIR="${LEDGER_ROOT}/会话记录"
DATE_STAMP="$(date '+%Y-%m-%d')"
TIME_STAMP="$(date '+%H:%M:%S')"
RECORD_FILE="${RECORDS_DIR}/${DATE_STAMP}.md"
FILTERED_CONTENT="$(printf '%s\n' "$CONTENT" | awk 'NF')"

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "校验通过（DryRun，未写入）：${RECORD_FILE}"
  printf '## %s | %s\n\n%s\n' "$TIME_STAMP" "$AGENT" "$FILTERED_CONTENT"
  exit 0
fi

mkdir -p "$RECORDS_DIR"
if [[ ! -f "$RECORD_FILE" ]]; then
  printf '# %s 会话记录\n\n' "$DATE_STAMP" > "$RECORD_FILE"
fi
printf '## %s | %s\n\n%s\n\n' "$TIME_STAMP" "$AGENT" "$FILTERED_CONTENT" >> "$RECORD_FILE"
echo "已写入会话台账：${RECORD_FILE}"
