#!/usr/bin/env bash
# 可选：仅检出 Codeberg 源码到 $BRIDGE_SOURCE_DIR（供复杂 matrix job 复用）
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/scripts/lib/common.sh"

require_env CODEBERG_OWNER
require_env CODEBERG_REPO
HOST="${CODEBERG_HOST:-codeberg.org}"
TOKEN="$(resolve_codeberg_token)"
REF="${SOURCE_REF:-main}"
DEST="${BRIDGE_SOURCE_DIR:-${RUNNER_TEMP:-/tmp}/codeberg-src}"

rm -rf "$DEST"
mkdir -p "$DEST"
CLONE_URL="https://oauth2:${TOKEN}@${HOST}/${CODEBERG_OWNER}/${CODEBERG_REPO}.git"
git clone --depth 1 --branch "$REF" "$CLONE_URL" "$DEST" \
  || { git clone --depth 1 "$CLONE_URL" "$DEST" && git -C "$DEST" checkout "$REF"; }
if [[ -f "$DEST/.gitmodules" ]]; then
  git -C "$DEST" submodule update --init --recursive || true
fi
echo "$DEST"
