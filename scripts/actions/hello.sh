#!/usr/bin/env bash
# 示例 action：验证桥接流水线（不拉业务仓）
set -euo pipefail
ROOT="${BRIDGE_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
# shellcheck source=../lib/common.sh
source "$ROOT/scripts/lib/common.sh"
# shellcheck source=../lib/github_release.sh
source "$ROOT/scripts/lib/github_release.sh"

log "hello action — smoke test"
ADIR="$(bridge_artifacts_dir)"
echo "hello from codeberg-gh-ci-bridge at $(date -u +%Y-%m-%dT%H:%M:%SZ)" > "${ADIR}/hello.txt"
echo "owner=${CODEBERG_OWNER:-} repo=${CODEBERG_REPO:-} ref=${SOURCE_REF:-}" >> "${ADIR}/hello.txt"

export GH_RELEASE_TAG="${GH_RELEASE_TAG:-bridge-hello-$(date -u +%Y%m%d%H%M%S)}"
export GH_RELEASE_TITLE="hello ${CODEBERG_OWNER:-}/${CODEBERG_REPO:-}"
export GH_RELEASE_BODY="Smoke test artifact for bridge."
export GH_RELEASE_PRERELEASE=true
github_create_release_with_assets

log "hello done"
