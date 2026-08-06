#!/usr/bin/env bash
# 根据 ACTION 名称分发到 scripts/actions/<name>.sh
# 新增 action：1) 写 scripts/actions/foo.sh  2) 在 config/actions.json 登记  3) workflow inputs 加选项
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/scripts/lib/common.sh"

ACTION="${ACTION:-${1:-}}"
[[ -n "$ACTION" ]] || die "ACTION is required (e.g. web, mini-app, customer-service, hello)"

# 安全：仅允许字母数字、连字符、下划线
[[ "$ACTION" =~ ^[a-zA-Z0-9_-]+$ ]] || die "invalid ACTION name: $ACTION"

SCRIPT="$ROOT/scripts/actions/${ACTION}.sh"
[[ -f "$SCRIPT" ]] || die "action script not found: $SCRIPT (register it in config/actions.json and add the file)"

export BRIDGE_ROOT="$ROOT"
export BRIDGE_ARTIFACTS_DIR="${BRIDGE_ARTIFACTS_DIR:-$(bridge_artifacts_dir)}"
mkdir -p "$BRIDGE_ARTIFACTS_DIR"

log "running action=${ACTION} script=${SCRIPT}"
log "artifacts=${BRIDGE_ARTIFACTS_DIR}"

# 透传构建上下文（由 workflow 注入）
export CODEBERG_HOST="${CODEBERG_HOST:-codeberg.org}"
export CODEBERG_OWNER="${CODEBERG_OWNER:-}"
export CODEBERG_REPO="${CODEBERG_REPO:-}"
export SOURCE_REF="${SOURCE_REF:-}"
export SOURCE_SHA="${SOURCE_SHA:-}"
export VERSION="${VERSION:-}"
export EXTRA_ARGS="${EXTRA_ARGS:-}"

chmod +x "$SCRIPT" || true
bash "$SCRIPT"

log "action ${ACTION} finished"
