FROM ghcr.io/home-assistant/base:3.23
ARG PNPM_VERSION=9.15.9

SHELL ["/bin/ash", "-o", "pipefail", "-c"]

RUN apk add --no-cache nodejs npm git

WORKDIR /opt/netease-api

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
