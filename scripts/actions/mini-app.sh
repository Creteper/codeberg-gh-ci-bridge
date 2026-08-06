#!/usr/bin/env bash
# 构建 zhw-mini-app（默认 mp-alipay）
set -euo pipefail
ROOT="${BRIDGE_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
# shellcheck source=../lib/common.sh
source "$ROOT/scripts/lib/common.sh"
# shellcheck source=../lib/github_release.sh
source "$ROOT/scripts/lib/github_release.sh"

require_env CODEBERG_OWNER
require_env CODEBERG_REPO

HOST="${CODEBERG_HOST:-codeberg.org}"
TOKEN="$(resolve_codeberg_token)"
REF="${SOURCE_REF:-main}"
PLATFORM="${MINI_PLATFORM:-mp-alipay}"
WORK="${RUNNER_TEMP:-/tmp}/src-mini"
rm -rf "$WORK"
mkdir -p "$WORK"

CLONE_URL="https://oauth2:${TOKEN}@${HOST}/${CODEBERG_OWNER}/${CODEBERG_REPO}.git"
git clone --depth 1 --branch "$REF" "$CLONE_URL" "$WORK" \
  || { git clone --depth 1 "$CLONE_URL" "$WORK" && git -C "$WORK" checkout "$REF"; }

APP="${APP_DIR:-zhw-mini-app}"
corepack enable || true
corepack prepare pnpm@11.11.0 --activate || npm i -g pnpm@11.11.0

(cd "$WORK/$APP" && pnpm install)
case "$PLATFORM" in
  h5) (cd "$WORK/$APP" && pnpm run build:h5) ;;
  mp-weixin) (cd "$WORK/$APP" && pnpm run build:mp-weixin) ;;
  *) (cd "$WORK/$APP" && pnpm run build:mp-alipay) ;;
esac

VER="$(node -p "require('${WORK}/${APP}/package.json').version" 2>/dev/null || echo 0.0.0)"
SHA="$(git -C "$WORK" rev-parse --short HEAD)"
ADIR="$(bridge_artifacts_dir)"
SRC=""
for cand in "$WORK/$APP/dist/build/$PLATFORM" "$WORK/$APP/dist/build/mp-alipay" "$WORK/$APP/dist"; do
  [[ -d "$cand" ]] && SRC="$cand" && break
done
[[ -n "$SRC" ]] || die "mini-app dist not found"
ARCHIVE="${ADIR}/zhw-mini-app-${PLATFORM}-${VER}-${SHA}.tar.gz"
tar -czf "$ARCHIVE" -C "$(dirname "$SRC")" "$(basename "$SRC")"

export VERSION="$VER"
export SOURCE_SHA="$SHA"
export GH_RELEASE_TAG="${GH_RELEASE_TAG:-mini-v${VER}-${PLATFORM}-${SHA}}"
export GH_RELEASE_TITLE="zhw-mini-app ${PLATFORM} v${VER} (${SHA})"
export GH_RELEASE_BODY="platform=${PLATFORM}"
github_create_release_with_assets
