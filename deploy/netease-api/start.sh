#!/bin/sh
set -eu
cd /opt/netease-api
export NODE_ENV=production
export PORT="${PORT:-3000}"
exec node app.js
