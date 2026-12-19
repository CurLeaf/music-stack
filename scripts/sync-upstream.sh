#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  scripts/sync-upstream.sh <component> <ref>

Components and upstreams:
  server      music-assistant/server        (e.g. 2.11.1, stable, dev)
  mobile-app  music-assistant/mobile-app    (e.g. main)
  netease-api Kiranwin/api-enhanced         (e.g. a tag or pre-node_modules commit)

Examples:
  scripts/sync-upstream.sh server 2.11.1
  scripts/sync-upstream.sh mobile-app main
  scripts/sync-upstream.sh netease-api 984cc021b8598cf94c22134f32a8426887fb2de7
EOF
}

if [[ $# -ne 2 ]]; then
  usage >&2
  exit 2
fi

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo_root"

component=$1
ref=$2

case "$component" in
  server)
    remote=upstream-server
    url=https://github.com/music-assistant/server.git
    ;;
  mobile-app)
    remote=upstream-mobile-app
    url=https://github.com/music-assistant/mobile-app.git
    ;;
  netease-api)
    remote=upstream-netease-api
    url=https://github.com/Kiranwin/api-enhanced.git
    ;;
  *)
    echo "Unknown component: $component" >&2
    usage >&2
    exit 2
    ;;
esac

if git remote get-url "$remote" >/dev/null 2>&1; then
  git remote set-url "$remote" "$url"
else
  git remote add "$remote" "$url"
fi

echo "Syncing $component from $url @ $ref ..."
git subtree pull --prefix="$component" "$remote" "$ref" --squash -m "Sync $component from $ref"
echo "Done. Review the diff, update UPSTREAMS.md/compose.yaml if appropriate, then commit and push."
