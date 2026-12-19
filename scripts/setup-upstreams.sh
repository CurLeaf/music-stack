#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo_root"

ensure_remote() {
  local name=$1
  local url=$2

  if git remote get-url "$name" >/dev/null 2>&1; then
    git remote set-url "$name" "$url"
  else
    git remote add "$name" "$url"
  fi
  echo "remote $name -> $url"
}

ensure_remote upstream-server      https://github.com/music-assistant/server.git
ensure_remote upstream-mobile-app  https://github.com/music-assistant/mobile-app.git
ensure_remote upstream-netease-api https://github.com/Kiranwin/api-enhanced.git

echo "Upstream remotes ready."
