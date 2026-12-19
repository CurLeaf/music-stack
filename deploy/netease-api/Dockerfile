ARG BASE_IMAGE=ghcr.io/home-assistant/base:3.23
FROM ${BASE_IMAGE}
ARG PNPM_VERSION=9.15.9
ARG GIT_COMMIT=unknown

LABEL org.opencontainers.image.revision="${GIT_COMMIT}" \
      org.opencontainers.image.source="https://github.com/CurLeaf/music-stack"

SHELL ["/bin/ash", "-o", "pipefail", "-c"]

RUN apk add --no-cache nodejs npm git

WORKDIR /opt/netease-api

COPY .npmrc ./

ENV HUSKY=0 \
    npm_config_ignore_scripts=1

RUN npm install --global --no-fund --no-audit pnpm@${PNPM_VERSION}

COPY netease-api/package.json netease-api/pnpm-lock.yaml ./
RUN pnpm install --prod --frozen-lockfile --ignore-scripts \
    && rm -rf "$(pnpm store path --silent)" \
    && npm cache clean --force

COPY netease-api/ ./
COPY deploy/netease-api/start.sh /start.sh
RUN chmod +x /start.sh

EXPOSE 3000

CMD ["/start.sh"]
