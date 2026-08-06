#!/usr/bin/env bash
# 从 Codeberg 检出 monorepo（或指定仓）构建 zhw-web
set -euo pipefail
ROOT="${BRIDGE_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
# shellcheck source=../lib/common.sh
source "$ROOT/scripts/lib/common.sh"
# shellcheck source=../lib/github_release.sh
source "$ROOT/scripts/lib/github_release.sh"

require_env CODEBERG_OWNER
require_env CODEBERG_REPO
require_cmd git
require_cmd node

HOST="${CODEBERG_HOST:-codeberg.org}"
TOKEN="$(resolve_codeberg_token)"
REF="${SOURCE_REF:-main}"
WORK="${RUNNER_TEMP:-/tmp}/src-web"
rm -rf "$WORK"
mkdir -p "$WORK"

CLONE_URL="https://oauth2:${TOKEN}@${HOST}/${CODEBERG_OWNER}/${CODEBERG_REPO}.git"
log "clone ${HOST}/${CODEBERG_OWNER}/${CODEBERG_REPO} ref=${REF}"
git clone --depth 1 --branch "$REF" "$CLONE_URL" "$WORK" \
  || { git clone --depth 1 "$CLONE_URL" "$WORK" && git -C "$WORK" checkout "$REF"; }

# submodule（vendor）
if [[ -f "$WORK/.gitmodules" ]]; then
  git -C "$WORK" submodule update --init --recursive || true
fi

APP="${APP_DIR:-zhw-web}"
[[ -d "$WORK/$APP" ]] || die "app dir not found: $APP"

corepack enable || true
corepack prepare pnpm@11.11.0 --activate || npm i -g pnpm@11.11.0

if [[ -f "$WORK/vendor/zhw-libs/package.json" ]]; then
  (cd "$WORK/vendor/zhw-libs" && pnpm install && pnpm run build) || true
fi

(cd "$WORK/$APP" && pnpm install && pnpm run build)

VER="$(node -p "require('${WORK}/${APP}/package.json').version" 2>/dev/null || echo 0.0.0)"
SHA="$(git -C "$WORK" rev-parse --short HEAD)"
ADIR="$(bridge_artifacts_dir)"
ARCHIVE="${ADIR}/zhw-web-${VER}-${SHA}.tar.gz"
tar -czf "$ARCHIVE" -C "$WORK/$APP" dist
log "artifact $ARCHIVE"

export VERSION="$VER"
export SOURCE_SHA="$SHA"
export GH_RELEASE_TAG="${GH_RELEASE_TAG:-web-v${VER}-${SHA}}"
export GH_RELEASE_TITLE="zhw-web v${VER} (${SHA})"
export GH_RELEASE_BODY="Built from ${CODEBERG_OWNER}/${CODEBERG_REPO}@${REF}"
export GH_RELEASE_PRERELEASE="${RELEASE_PRERELEASE:-false}"
github_create_release_with_assets
