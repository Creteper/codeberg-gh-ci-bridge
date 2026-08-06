#!/usr/bin/env bash
# 本地或任意 CI 触发桥接（不要把 token 提交进库）
set -euo pipefail

GH_TOKEN="${GH_TOKEN:?}"
GH_OWNER="${GH_OWNER:?}"
GH_REPO="${GH_REPO:-codeberg-gh-ci-bridge}"

ACTION="${ACTION:-hello}"
CODEBERG_OWNER="${CODEBERG_OWNER:?}"
CODEBERG_REPO="${CODEBERG_REPO:?}"
SOURCE_REF="${SOURCE_REF:-main}"
SECRET_KEY="${SECRET_KEY:-}"

curl -fsS -X POST \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer ${GH_TOKEN}" \
  -H "Content-Type: application/json" \
  "https://api.github.com/repos/${GH_OWNER}/${GH_REPO}/dispatches" \
  -d "$(cat <<EOF
{
  "event_type": "codeberg-build",
  "client_payload": {
    "action": "${ACTION}",
    "codeberg_host": "codeberg.org",
    "codeberg_owner": "${CODEBERG_OWNER}",
    "codeberg_repo": "${CODEBERG_REPO}",
    "source_ref": "${SOURCE_REF}",
    "secret_key": "${SECRET_KEY}",
    "prerelease": false
  }
}
EOF
)"

echo "ok"
