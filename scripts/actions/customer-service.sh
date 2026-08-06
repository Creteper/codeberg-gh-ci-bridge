#!/usr/bin/env bash
# 客服端 Tauri Linux 构建（ubuntu-latest）
# 多平台可后续拆 matrix workflow，仍走同一套 publish 收尾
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
WORK="${RUNNER_TEMP:-/tmp}/src-cs"
rm -rf "$WORK"
mkdir -p "$WORK"

CLONE_URL="https://oauth2:${TOKEN}@${HOST}/${CODEBERG_OWNER}/${CODEBERG_REPO}.git"
git clone --depth 1 --branch "$REF" "$CLONE_URL" "$WORK" \
  || { git clone --depth 1 "$CLONE_URL" "$WORK" && git -C "$WORK" checkout "$REF"; }
if [[ -f "$WORK/.gitmodules" ]]; then
  git -C "$WORK" submodule update --init --recursive || true
fi

# 系统依赖（GitHub ubuntu-latest）
if command -v sudo >/dev/null; then SUDO=sudo; else SUDO=; fi
$SUDO apt-get update
$SUDO apt-get install -y --no-install-recommends \
  build-essential curl wget file libssl-dev \
  libwebkit2gtk-4.1-dev libayatana-appindicator3-dev librsvg2-dev \
  patchelf libgtk-3-dev libxdo-dev || true

if ! command -v rustc >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
fi
# shellcheck disable=SC1091
source "$HOME/.cargo/env" 2>/dev/null || export PATH="$HOME/.cargo/bin:$PATH"

corepack enable || true
corepack prepare pnpm@11.11.0 --activate || npm i -g pnpm@11.11.0

if [[ -f "$WORK/vendor/zhw-libs/package.json" ]]; then
  (cd "$WORK/vendor/zhw-libs" && pnpm install && pnpm run build) || true
fi

APP="${APP_DIR:-zhw-customer-service}"
(cd "$WORK/$APP" && pnpm install)
if [[ ! -f "$WORK/$APP/.env" ]]; then
  printf '%s\n' \
    'VITE_BACKEND_BASE_URL="https://back.zhwapp.com"' \
    'VITE_GO_BASE_URL="https://im.zhwapp.com"' \
    > "$WORK/$APP/.env"
fi
(cd "$WORK/$APP" && pnpm run build && pnpm exec tauri build --bundles appimage,deb)

ADIR="$(bridge_artifacts_dir)"
mapfile -t BUNDLES < <(find "$WORK/$APP/src-tauri/target" \( -name '*.AppImage' -o -name '*.deb' \) -type f 2>/dev/null || true)
[[ ${#BUNDLES[@]} -gt 0 ]] || die "no tauri bundles"
for f in "${BUNDLES[@]}"; do cp -v "$f" "$ADIR/"; done

VER="$(node -p "require('${WORK}/${APP}/package.json').version")"
SHA="$(git -C "$WORK" rev-parse --short HEAD)"
export VERSION="$VER"
export SOURCE_SHA="$SHA"
export GH_RELEASE_TAG="${GH_RELEASE_TAG:-cs-v${VER}-linux-${SHA}}"
export GH_RELEASE_TITLE="zhw-customer-service v${VER} linux (${SHA})"
export GH_RELEASE_BODY="Linux AppImage + deb"
export FETCH_CHANGELOG=true
export CHANGELOG_PATH="${CHANGELOG_PATH:-zhw-customer-service/public/update.md}"
github_create_release_with_assets
