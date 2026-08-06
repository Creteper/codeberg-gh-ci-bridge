#!/usr/bin/env bash
# 公共工具：日志、环境校验、产物目录
set -euo pipefail

log()  { echo "[bridge] $*"; }
warn() { echo "[bridge] WARN: $*" >&2; }
die()  { echo "[bridge] ERROR: $*" >&2; exit 1; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "missing command: $1"
}

require_env() {
  local name="$1"
  [[ -n "${!name:-}" ]] || die "missing env: $name"
}

# 产物根目录（action 脚本把文件放这里）
bridge_artifacts_dir() {
  local d="${BRIDGE_ARTIFACTS_DIR:-${GITHUB_WORKSPACE:-.}/artifacts}"
  mkdir -p "$d"
  echo "$d"
}

# 写入 GitHub Step Summary / 输出给后续 publish 步骤
bridge_set_output() {
  local key="$1"
  local value="$2"
  if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    # 多行安全
    if [[ "$value" == *$'\n'* ]]; then
      {
        echo "${key}<<BRIDGE_EOF"
        echo "$value"
        echo "BRIDGE_EOF"
      } >> "$GITHUB_OUTPUT"
    else
      echo "${key}=${value}" >> "$GITHUB_OUTPUT"
    fi
  fi
}

bridge_append_summary() {
  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    echo "$*" >> "$GITHUB_STEP_SUMMARY"
  fi
}

# 解析 CODEBERG_TOKEN：支持按项目后缀
# secret_key=OVERTHEMOUNTAIN_ZHW → 优先 CODEBERG_TOKEN_OVERTHEMOUNTAIN_ZHW，否则 CODEBERG_TOKEN
resolve_codeberg_token() {
  local key="${CODEBERG_SECRET_KEY:-}"
  if [[ -n "$key" ]]; then
    local upper
    upper="$(echo "$key" | tr '[:lower:]-' '[:upper:]_')"
    local named="CODEBERG_TOKEN_${upper}"
    if [[ -n "${!named:-}" ]]; then
      echo "${!named}"
      return 0
    fi
    warn "secret ${named} empty, fallback to CODEBERG_TOKEN"
  fi
  [[ -n "${CODEBERG_TOKEN:-}" ]] || die "CODEBERG_TOKEN (or CODEBERG_TOKEN_<SECRET_KEY>) is required"
  echo "$CODEBERG_TOKEN"
}
