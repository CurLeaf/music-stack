#!/usr/bin/env bash
# 首尔上线：更新 compose/.env → docker compose pull → up → 健康检查
# 用法: bash infra/deploy.sh <VERSION>
set -euo pipefail

VERSION="${1:?用法: infra/deploy.sh <VERSION>}"
if ! [[ "$VERSION" =~ ^[0-9A-Za-z._-]+$ ]]; then
  echo "VERSION 非法：$VERSION" >&2
  exit 2
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REG="${REGISTRY_CNB:-docker.cnb.cool/qzsyzn/docker}"
SERVER_IMAGE="${MUSIC_ASSISTANT_SERVER_IMAGE:-ghcr.io/music-assistant/server:${MUSIC_ASSISTANT_SERVER_VERSION:-2.11.1}}"
HOST="${MUSIC_STACK_SSH_HOST:-seoul}"
APP_DIR="${MUSIC_STACK_APP_DIR:-/srv/music-stack}"
SSH_OPTS_STR="${MUSIC_STACK_SSH_OPTS:--o ProxyJump=buildfarm}"
PUBLIC_URL="${MUSIC_STACK_PUBLIC_URL:-https://music.aidagarfield.com/}"

# shellcheck disable=SC2086
ssh $SSH_OPTS_STR -o ConnectTimeout=20 "$HOST" true

# shellcheck disable=SC2086
ssh $SSH_OPTS_STR "$HOST" "sudo -n mkdir -p '$APP_DIR' && sudo -n tee '$APP_DIR/compose.yaml' >/dev/null" < "$ROOT/compose.yaml"

# shellcheck disable=SC2086
ssh $SSH_OPTS_STR "$HOST" "sudo -n env APP_DIR='$APP_DIR' VERSION='$VERSION' REG='$REG' SERVER_IMAGE='$SERVER_IMAGE' bash -s" <<'REMOTE'
set -euo pipefail
cd "$APP_DIR"
touch .env

update_env() {
  local key="$1" value="$2"
  if grep -q "^${key}=" .env; then
    sed -i "s|^${key}=.*|${key}=${value}|" .env
  else
    printf '%s=%s\n' "$key" "$value" >> .env
  fi
}

update_env MUSIC_ASSISTANT_SERVER_IMAGE "$SERVER_IMAGE"
update_env NETEASE_API_IMAGE "$REG/music-assistant-netease-api:$VERSION"

COMPOSE=(docker compose --project-directory "$APP_DIR" -f "$APP_DIR/compose.yaml")
"${COMPOSE[@]}" pull
"${COMPOSE[@]}" up -d --remove-orphans

echo "== 等待 Music Assistant:8095 =="
for i in $(seq 1 45); do
  if curl -fsS --max-time 3 "http://127.0.0.1:8095/" >/dev/null 2>&1; then
    echo "HEALTH_OK attempt=$i"
    docker inspect music-assistant-server --format 'server_image={{.Config.Image}}'
    docker inspect music-assistant-netease-api --format 'netease_image={{.Config.Image}}'
    "${COMPOSE[@]}" ps
    exit 0
  fi
  sleep 2
done

echo "!! 健康检查失败，查看日志" >&2
"${COMPOSE[@]}" logs --tail=80 music-assistant-server netease-api || true
exit 2
REMOTE

echo "== 公网健康检查 $PUBLIC_URL =="
for i in $(seq 1 15); do
  if curl -fsS --max-time 5 "$PUBLIC_URL" >/dev/null 2>&1; then
    echo "PUBLIC_OK attempt=$i"
    echo "上线完成：netease-api=$VERSION，server=$SERVER_IMAGE（数据目录仍为 /srv/music-assistant/data）"
    exit 0
  fi
  sleep 2
done

echo "!! 公网健康检查失败：$PUBLIC_URL" >&2
exit 2
