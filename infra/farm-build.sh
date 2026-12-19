#!/usr/bin/env bash
# 构建农场构建 netease-api + 镜像官方 Music Assistant server → 推 CNB →（可选）首尔上线。
#
# 用法:
#   bash infra/farm-build.sh                 构建并推送，打印 VERSION 与 digest
#   bash infra/farm-build.sh --deploy        构建推送后直接上线首尔
#   bash infra/farm-build.sh --dry-run       只打印将提交的农场脚本，不执行
#   VERSION=202612191500 bash infra/farm-build.sh
#
# 环境变量:
#   VERSION                            时间戳 tag，默认当前 YYYYMMDDHHmm
#   REGISTRY_CNB                       CNB 仓库前缀，默认 docker.cnb.cool/qzsyzn/docker
#   MUSIC_ASSISTANT_SERVER_VERSION     官方 server 版本，默认 2.11.1
#   MUSIC_ASSISTANT_SERVER_SOURCE_IMAGE 官方 server 拉取地址（含代理前缀）
#   NETEASE_BASE_IMAGE                 netease-api 构建基础镜像（含代理前缀）
#   FARM_SRC_PORT                      局域网源码 HTTP 端口，默认 8124
#   FARM_TIMEOUT                       等构建农场超时秒数，默认 3600
#   MUSIC_STACK_SSH_OPTS               首尔 ssh 额外参数，默认 -o ProxyJump=buildfarm
# <<<帮助结束>>>
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

REG="${REGISTRY_CNB:-docker.cnb.cool/qzsyzn/docker}"
VERSION="${VERSION:-$(date +%Y%m%d%H%M)}"
PORT="${FARM_SRC_PORT:-8124}"
TIMEOUT="${FARM_TIMEOUT:-3600}"
SSH_OPTS_STR="${MUSIC_STACK_SSH_OPTS:--o ProxyJump=buildfarm}"
BF="${BF_CLI:-$HOME/.cursor/skills/build-farm/scripts/bf.py}"
FARM_HOST="${FARM_HOST:-192.168.1.19}"
SRC_DIR="/tmp/music-stack-src-$VERSION"
SERVER_VERSION="${MUSIC_ASSISTANT_SERVER_VERSION:-2.11.1}"
SERVER_SOURCE_IMAGE="${MUSIC_ASSISTANT_SERVER_SOURCE_IMAGE:-llm-proxy.b.nps.qzsyzn.com/ghcr.io/music-assistant/server:$SERVER_VERSION}"
NETEASE_BASE_IMAGE="${NETEASE_BASE_IMAGE:-llm-proxy.b.nps.qzsyzn.com/ghcr.io/home-assistant/base:3.23}"
DEPLOY=0
DRY_RUN=0

while [ $# -gt 0 ]; do
  case "$1" in
    --deploy) DEPLOY=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) sed -n '2,/<<<帮助结束>>>/p' "$0" | sed '$d;s/^# \{0,1\}//'; exit 0 ;;
    *) echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

if ! [[ "$VERSION" =~ ^[0-9A-Za-z._-]+$ ]]; then
  echo "!! VERSION 只能包含字母、数字、点、下划线和连字符：$VERSION" >&2
  exit 2
fi

SHA="$(git rev-parse HEAD)"
SHORT="$(git rev-parse --short HEAD)"

if [ -n "$(git status --porcelain)" ]; then
  echo "!! 工作区有未提交改动：镜像标的是 HEAD（$SHORT），内容却不一致。先提交并 push。" >&2
  exit 1
fi
if [ "$(git rev-parse origin/main 2>/dev/null || true)" != "$SHA" ]; then
  echo "!! HEAD（$SHORT）与本地记录的 origin/main 不一致；先 push，或 git fetch origin 后确认。" >&2
  exit 1
fi

if [ "$DRY_RUN" = 0 ] && ! python3 "$BF" check; then
  echo "!! 构建农场不可用或令牌失效；先运行 python3 $BF check 排查。" >&2
  exit 1
fi

LAN_IP="$(ip route get "$FARM_HOST" | awk '{for(i=1;i<=NF;i++) if($i=="src") {print $(i+1); exit}}')"
[ -n "$LAN_IP" ] || { echo "取不到到 $FARM_HOST 的源地址，先确认在同一网段" >&2; exit 1; }
SRC_URL="http://$LAN_IP:$PORT/music-stack-$VERSION.tar.gz"

rm -rf "$SRC_DIR"
mkdir -p "$SRC_DIR"
git archive --format=tar.gz -o "$SRC_DIR/music-stack-$VERSION.tar.gz" HEAD \
  .npmrc netease-api deploy/netease-api .dockerignore
echo "== 源码包 $(du -h "$SRC_DIR/music-stack-$VERSION.tar.gz" | cut -f1) → $SRC_URL"

FARM_SH="$SRC_DIR/farm-build.sh"
cat >"$FARM_SH" <<'FARM'
set -euo pipefail
: "${VERSION:?}" "${SHA:?}" "${REG:?}" "${SRC_URL:?}" \
  "${SERVER_VERSION:?}" "${SERVER_SOURCE_IMAGE:?}" "${NETEASE_BASE_IMAGE:?}"

progress() { echo "##BF-PROGRESS $1"; }

push_retry() {
  local img="$1" i
  for i in 1 2 3 4; do
    if docker push "$img"; then return 0; fi
    echo "push retry $i/4: $img" >&2
    sleep $((10 * (2 ** (i - 1))))
  done
  echo "!! 推送失败：$img" >&2
  return 1
}

pull_retry() {
  local img="$1" i
  for i in 1 2 3 4; do
    if docker pull --platform linux/amd64 "$img"; then return 0; fi
    echo "pull retry $i/4: $img" >&2
    sleep $((15 * i))
  done
  echo "!! 拉取失败：$img" >&2
  return 1
}

WORK="/tmp/music-stack-src-$VERSION"
echo "== 取源码 $SRC_URL"
rm -rf "$WORK" && mkdir -p "$WORK"
curl -fsS --retry 5 --retry-delay 3 -o "$WORK.tar.gz" "$SRC_URL"
tar xzf "$WORK.tar.gz" -C "$WORK"
cd "$WORK"

progress '{"done":0,"total":3,"label":"netease-api build"}'
echo "== 构建 netease-api"
docker build \
  --build-arg GIT_COMMIT="$SHA" \
  --build-arg BASE_IMAGE="$NETEASE_BASE_IMAGE" \
  -f deploy/netease-api/Dockerfile \
  -t "$REG/music-assistant-netease-api:$VERSION" .
got="$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$REG/music-assistant-netease-api:$VERSION")"
[ "$got" = "$SHA" ] || { echo "!! netease-api revision=$got，期望 $SHA" >&2; exit 1; }
docker tag "$REG/music-assistant-netease-api:$VERSION" "$REG/music-assistant-netease-api:latest"
echo "== 推送 netease-api"
push_retry "$REG/music-assistant-netease-api:$VERSION"
push_retry "$REG/music-assistant-netease-api:latest"

progress '{"done":1,"total":3,"label":"server mirror"}'
echo "== 拉取官方 server $SERVER_VERSION"
pull_retry "$SERVER_SOURCE_IMAGE"
got="$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.version"}}' "$SERVER_SOURCE_IMAGE")"
[ "$got" = "$SERVER_VERSION" ] || { echo "!! server version=$got，期望 $SERVER_VERSION" >&2; exit 1; }
docker tag "$SERVER_SOURCE_IMAGE" "$REG/music-assistant-server:$VERSION"
docker tag "$SERVER_SOURCE_IMAGE" "$REG/music-assistant-server:$SERVER_VERSION"
docker tag "$SERVER_SOURCE_IMAGE" "$REG/music-assistant-server:latest"
echo "== 推送 server mirror"
push_retry "$REG/music-assistant-server:$VERSION"
push_retry "$REG/music-assistant-server:$SERVER_VERSION"
push_retry "$REG/music-assistant-server:latest"

progress '{"done":2,"total":3,"label":"summary"}'
for img in \
  "$REG/music-assistant-netease-api:$VERSION" \
  "$REG/music-assistant-server:$VERSION"; do
  digests="$(docker image inspect --format '{{json .RepoDigests}}' "$img")"
  echo "SUMMARY $img digest=$digests"
done
echo "BUILD_PUSH_OK $VERSION"
FARM

if [ "$DRY_RUN" = 1 ]; then
  echo "== 农场脚本 $FARM_SH =="
  cat "$FARM_SH"
  echo "== 提交命令 =="
  echo "python3 $BF submit --name music-stack-$VERSION --project music-stack --no-source -f $FARM_SH \\"
  echo "  --env VERSION=$VERSION --env SHA=$SHA --env REG=$REG --env SRC_URL=$SRC_URL \\"
  echo "  --env SERVER_VERSION=$SERVER_VERSION --env SERVER_SOURCE_IMAGE=$SERVER_SOURCE_IMAGE \\"
  echo "  --env NETEASE_BASE_IMAGE=$NETEASE_BASE_IMAGE --wait"
  exit 0
fi

python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$SRC_DIR" >/dev/null 2>&1 &
HTTP_PID=$!
cleanup() { kill "$HTTP_PID" 2>/dev/null || true; }
trap cleanup EXIT
sleep 1
curl -fsS -o /dev/null "$SRC_URL" || { echo "!! 源码包 $SRC_URL 取不到" >&2; exit 1; }

LOG="/tmp/music-stack-farm-$VERSION.log"
echo "== 提交农场（日志 $LOG）"
set +e
python3 "$BF" submit --name "music-stack-$VERSION" --project music-stack --no-source \
  -f "$FARM_SH" \
  --env "VERSION=$VERSION" --env "SHA=$SHA" --env "REG=$REG" --env "SRC_URL=$SRC_URL" \
  --env "SERVER_VERSION=$SERVER_VERSION" \
  --env "SERVER_SOURCE_IMAGE=$SERVER_SOURCE_IMAGE" \
  --env "NETEASE_BASE_IMAGE=$NETEASE_BASE_IMAGE" \
  --wait --wait-timeout "$TIMEOUT" --quiet --tail 60 2>&1 | tee "$LOG"
RC=${PIPESTATUS[0]}
set -e

if [ "$RC" -ne 0 ] || ! grep -q "BUILD_PUSH_OK $VERSION" "$LOG"; then
  echo "!! 农场构建/推送没成功；先看 $LOG 与 bf.py progress <id> --json" >&2
  exit 1
fi
grep -E '^SUMMARY ' "$LOG" || true

if [ "$DEPLOY" = 1 ]; then
  echo "== 首尔上线 $VERSION"
  # shellcheck disable=SC2086
  bash "$ROOT/infra/deploy.sh" "$VERSION"
fi

echo
echo "VERSION=$VERSION  SHA=$SHA  SERVER_VERSION=$SERVER_VERSION"
echo "镜像：$REG/music-assistant-server:$VERSION"
echo "      $REG/music-assistant-netease-api:$VERSION"
echo "回滚：bash infra/deploy.sh <旧 VERSION>"
