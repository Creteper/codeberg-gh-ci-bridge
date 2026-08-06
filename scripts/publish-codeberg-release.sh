#!/usr/bin/env bash
# GitHub 构建收尾：根据 artifacts 中的 GitHub 下载链接，在 Codeberg 创建/更新 Release
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/scripts/lib/common.sh"
# shellcheck source=lib/codeberg.sh
source "$ROOT/scripts/lib/codeberg.sh"

require_env CODEBERG_OWNER
require_env CODEBERG_REPO
require_env RELEASE_TAG

ARTIFACTS="$(bridge_artifacts_dir)"
GH_ASSETS_MD=""
if [[ -f "${ARTIFACTS}/.gh-assets.md" ]]; then
  GH_ASSETS_MD="$(cat "${ARTIFACTS}/.gh-assets.md")"
fi
GH_RELEASE_URL=""
if [[ -f "${ARTIFACTS}/.gh-release-url" ]]; then
  GH_RELEASE_URL="$(cat "${ARTIFACTS}/.gh-release-url")"
fi

# 可选：从 Codeberg 拉 update.md 章节（客服端）
CHANGELOG=""
if [[ "${FETCH_CHANGELOG:-false}" == "true" ]]; then
  local_path="${CHANGELOG_PATH:-public/update.md}"
  set +e
  CHANGELOG="$(codeberg_get_file_raw "$CODEBERG_OWNER" "$CODEBERG_REPO" "$local_path" "${SOURCE_REF:-}" 2>/dev/null)"
  set -e
  if [[ -n "$CHANGELOG" && -n "${VERSION:-}" && -f "$ROOT/scripts/lib/extract-changelog.py" ]]; then
    CHANGELOG="$(echo "$CHANGELOG" | python3 "$ROOT/scripts/lib/extract-changelog.py" - "$VERSION" 2>/dev/null || echo "$CHANGELOG")"
  fi
fi

TITLE="${RELEASE_TITLE:-${ACTION:-build} ${VERSION:-} (${SOURCE_SHA:-unknown})}"

BODY="$(cat <<EOF
## 构建信息

| 项 | 值 |
| --- | --- |
| Action | \`${ACTION:-unknown}\` |
| Version | \`${VERSION:-}\` |
| Codeberg | \`${CODEBERG_OWNER}/${CODEBERG_REPO}\` |
| Ref | \`${SOURCE_REF:-}\` |
| Commit | \`${SOURCE_SHA:-}\` |
| GitHub Release | ${GH_RELEASE_URL:-n/a} |

## 下载（GitHub Release）

${GH_ASSETS_MD:-_（无上传产物）_}

---

## 更新说明

${CHANGELOG:-_（未拉取 changelog）_}

---
_由 [codeberg-gh-ci-bridge](https://github.com) GitHub Actions 构建并回写。_
EOF
)"

export RELEASE_TAG
export RELEASE_TITLE="$TITLE"
export RELEASE_BODY="$BODY"
export RELEASE_PRERELEASE="${RELEASE_PRERELEASE:-false}"
# 默认不把大文件再传 Codeberg；需要时设 UPLOAD_TO_CODEBERG=true
if [[ "${UPLOAD_TO_CODEBERG:-false}" == "true" ]]; then
  export RELEASE_UPLOAD_FILES
  RELEASE_UPLOAD_FILES="$(find "$ARTIFACTS" -type f ! -name '.*' | tr '\n' ' ')"
fi

codeberg_create_release
log "Codeberg release published: ${RELEASE_TAG}"
