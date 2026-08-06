#!/usr/bin/env bash
# Codeberg / Forgejo API 封装
set -euo pipefail

# shellcheck source=common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

codeberg_api_base() {
  local host="${CODEBERG_HOST:-codeberg.org}"
  host="${host#https://}"
  host="${host#http://}"
  host="${host%/}"
  echo "https://${host}/api/v1"
}

codeberg_auth_header() {
  local token
  token="$(resolve_codeberg_token)"
  echo "Authorization: token ${token}"
}

# GET /repos/{owner}/{repo}/contents/{path}?ref=
codeberg_get_file_raw() {
  local owner="$1" repo="$2" path="$3" ref="${4:-}"
  local url
  url="$(codeberg_api_base)/repos/${owner}/${repo}/raw/${path}"
  if [[ -n "$ref" ]]; then
    url+="?ref=$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1], safe=''))" "$ref")"
  fi
  curl -fsSL -H "$(codeberg_auth_header)" "$url"
}

# 创建或复用 release，并可选上传本地文件；body 中可含 GitHub 下载链接
# 环境变量：
#   CODEBERG_OWNER CODEBERG_REPO
#   RELEASE_TAG RELEASE_TITLE RELEASE_BODY
#   RELEASE_PRERELEASE=true|false
#   RELEASE_UPLOAD_FILES  空格分隔本地路径（可选，一般大文件只放 GitHub）
codeberg_create_release() {
  require_cmd curl
  require_cmd python3
  require_env CODEBERG_OWNER
  require_env CODEBERG_REPO
  require_env RELEASE_TAG

  local owner="$CODEBERG_OWNER"
  local repo="$CODEBERG_REPO"
  local tag="$RELEASE_TAG"
  local title="${RELEASE_TITLE:-$tag}"
  local body="${RELEASE_BODY:-}"
  local pre="${RELEASE_PRERELEASE:-false}"
  local pre_bool=false
  case "${pre,,}" in true|1|yes) pre_bool=true ;; esac

  local api base
  base="$(codeberg_api_base)"
  local auth
  auth="$(codeberg_auth_header)"

  log "Codeberg release ${owner}/${repo} tag=${tag}"

  local tag_enc
  tag_enc="$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1], safe=''))" "$tag")"

  local existing release_id
  set +e
  existing="$(curl -fsS -H "$auth" -H "Content-Type: application/json" \
    "${base}/repos/${owner}/${repo}/releases/tags/${tag_enc}" 2>/dev/null)"
  local ec=$?
  set -e

  release_id=""
  if [[ $ec -eq 0 && -n "$existing" ]]; then
    release_id="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])' <<<"$existing" 2>/dev/null || true)"
  fi

  if [[ -z "$release_id" ]]; then
    local payload
    payload="$(TAG="$tag" TITLE="$title" BODY="$body" PRE="$pre_bool" python3 - <<'PY'
import json, os
print(json.dumps({
  "tag_name": os.environ["TAG"],
  "name": os.environ["TITLE"],
  "body": os.environ["BODY"],
  "draft": False,
  "prerelease": os.environ["PRE"].lower() in ("true", "1", "yes"),
}))
PY
)"
    local resp
    resp="$(curl -fsS -X POST -H "$auth" -H "Content-Type: application/json" \
      -d "$payload" "${base}/repos/${owner}/${repo}/releases")"
    release_id="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])' <<<"$resp")"
    log "created Codeberg release id=${release_id}"
  else
    log "reuse Codeberg release id=${release_id}"
    # 更新 body（写入 GitHub 链接）
    local payload
    payload="$(TITLE="$title" BODY="$body" PRE="$pre_bool" python3 - <<'PY'
import json, os
print(json.dumps({
  "name": os.environ["TITLE"],
  "body": os.environ["BODY"],
  "prerelease": os.environ["PRE"].lower() in ("true", "1", "yes"),
}))
PY
)"
    curl -fsS -X PATCH -H "$auth" -H "Content-Type: application/json" \
      -d "$payload" "${base}/repos/${owner}/${repo}/releases/${release_id}" >/dev/null
  fi

  if [[ -n "${RELEASE_UPLOAD_FILES:-}" ]]; then
    for f in $RELEASE_UPLOAD_FILES; do
      [[ -f "$f" ]] || { warn "skip missing $f"; continue; }
      local base_name qname
      base_name="$(basename "$f")"
      qname="$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1]))" "$base_name")"
      log "upload asset to Codeberg: $base_name"
      curl -fsS -X POST -H "$auth" -H "Content-Type: application/octet-stream" \
        --data-binary @"$f" \
        "${base}/repos/${owner}/${repo}/releases/${release_id}/assets?name=${qname}" >/dev/null
    done
  fi

  echo "$release_id"
}
