#!/usr/bin/env bash
# 在当前 GitHub 仓库创建 Release 并上传 artifacts 目录产物
set -euo pipefail

# shellcheck source=common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

# 环境变量：
#   GITHUB_TOKEN / GH_TOKEN
#   GITHUB_REPOSITORY (owner/repo)
#   GH_RELEASE_TAG GH_RELEASE_TITLE GH_RELEASE_BODY
#   GH_RELEASE_FILES 空格分隔 或目录 BRIDGE_ARTIFACTS_DIR
github_create_release_with_assets() {
  require_cmd curl
  require_cmd python3
  require_cmd jq

  local token="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
  [[ -n "$token" ]] || die "GITHUB_TOKEN required"
  require_env GITHUB_REPOSITORY
  require_env GH_RELEASE_TAG

  local repo="$GITHUB_REPOSITORY"
  local tag="$GH_RELEASE_TAG"
  local title="${GH_RELEASE_TITLE:-$tag}"
  local body="${GH_RELEASE_BODY:-Built by codeberg-gh-ci-bridge}"
  local api="${GITHUB_API_URL:-https://api.github.com}"

  log "GitHub release ${repo} tag=${tag}"

  # 若 tag 不存在，由 soft 创建 release 时带 target_commitish
  local payload
  payload="$(python3 - <<PY
import json, os
print(json.dumps({
  "tag_name": os.environ["TAG"],
  "name": os.environ["TITLE"],
  "body": os.environ["BODY"],
  "draft": False,
  "prerelease": os.environ.get("PRE", "false").lower() == "true",
  "target_commitish": os.environ.get("TARGET", "main"),
}))
PY
)" 
  # fix env pass
  payload="$(TAG="$tag" TITLE="$title" BODY="$body" PRE="${GH_RELEASE_PRERELEASE:-false}" TARGET="${GITHUB_SHA:-main}" python3 - <<'PY'
import json, os
print(json.dumps({
  "tag_name": os.environ["TAG"],
  "name": os.environ["TITLE"],
  "body": os.environ["BODY"],
  "draft": False,
  "prerelease": os.environ.get("PRE", "false").lower() in ("true", "1", "yes"),
  "target_commitish": os.environ.get("TARGET", "main")[:40] if os.environ.get("TARGET") else "main",
}))
PY
)"

  local resp release_id upload_url
  set +e
  resp="$(curl -fsS -X POST \
    -H "Authorization: Bearer ${token}" \
    -H "Accept: application/vnd.github+json" \
    -H "Content-Type: application/json" \
    -d "$payload" \
    "${api}/repos/${repo}/releases" 2>/dev/null)"
  local ec=$?
  set -e

  if [[ $ec -ne 0 || -z "$resp" ]]; then
    # 可能已存在
    resp="$(curl -fsS \
      -H "Authorization: Bearer ${token}" \
      -H "Accept: application/vnd.github+json" \
      "${api}/repos/${repo}/releases/tags/${tag}")"
  fi

  release_id="$(echo "$resp" | jq -r .id)"
  upload_url="$(echo "$resp" | jq -r .upload_url | sed 's/{?name,label}//')"
  [[ "$release_id" != "null" && -n "$release_id" ]] || die "failed to create/get GitHub release"

  local files=()
  if [[ -n "${GH_RELEASE_FILES:-}" ]]; then
    # shellcheck disable=SC2206
    files=($GH_RELEASE_FILES)
  else
    local adir
    adir="$(bridge_artifacts_dir)"
    while IFS= read -r -d '' f; do
      files+=("$f")
    done < <(find "$adir" -type f -print0 2>/dev/null || true)
  fi

  local asset_lines=()
  for f in "${files[@]:-}"; do
    [[ -f "$f" ]] || continue
    local name
    name="$(basename "$f")"
    log "upload GitHub asset: $name"
    local asset_json
    asset_json="$(curl -fsS -X POST \
      -H "Authorization: Bearer ${token}" \
      -H "Accept: application/vnd.github+json" \
      -H "Content-Type: application/octet-stream" \
      --data-binary @"$f" \
      "${upload_url}?name=$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1]))" "$name")")"
    local browser_url
    browser_url="$(echo "$asset_json" | jq -r .browser_download_url)"
    asset_lines+=("- [${name}](${browser_url})")
    log "  -> $browser_url"
  done

  # 输出给后续 Codeberg body
  local md
  md="$(printf '%s\n' "${asset_lines[@]:-}")"
  bridge_set_output "gh_release_tag" "$tag"
  bridge_set_output "gh_release_url" "https://github.com/${repo}/releases/tag/${tag}"
  bridge_set_output "gh_assets_md" "$md"
  # 也写文件方便下一步
  local outdir
  outdir="$(bridge_artifacts_dir)"
  printf '%s\n' "$md" > "${outdir}/.gh-assets.md"
  echo "https://github.com/${repo}/releases/tag/${tag}" > "${outdir}/.gh-release-url"
  echo "$tag" > "${outdir}/.gh-release-tag"

  echo "$md"
}
