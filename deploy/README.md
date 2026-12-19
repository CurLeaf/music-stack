# 首尔部署

## 当前线上状态（代码统一后、切换前）

- 旧部署目录：`/srv/music-assistant`（`compose.yaml` + `netease-api/Dockerfile` + `start.sh`）
- 数据目录：`/srv/music-assistant/data`（唯一需要保留的运行时状态）
- 容器：`music-assistant-server`（`ghcr.io/music-assistant/server:2.11.0`）和 `music-assistant-netease-api`（本地构建 `4.35.1`）
- 反向代理：`/srv/xiaoji/infra/Caddyfile` 中的 `music.aidagarfield.com` → `172.19.0.1:8095`
- 本仓库的 `compose.yaml` 和 `deploy/netease-api/` 是统一后的部署定义；尚未替换线上旧文件。

## 切换到本仓库（确认后执行）

1. 备份旧部署文件和数据目录的挂载点（数据目录本身不要删除）。
2. 在服务器上克隆仓库到 `/srv/music-stack`（不要克隆进数据目录）：

   ```bash
   git clone https://github.com/CurLeaf/music-stack.git /srv/music-stack
   ```

3. 检查 `compose.yaml` 的数据挂载仍指向 `/srv/music-assistant/data`。
4. 构建并启动：

   ```bash
   cd /srv/music-stack
   sudo docker compose config -q
   sudo docker compose up -d --build
   ```

5. 检查容器、日志和 `https://music.aidagarfield.com`；确认无误后再移除旧的 `/srv/music-assistant/compose.yaml` 与 `/srv/music-assistant/netease-api/`，保留 `data/`。

注意：新镜像构建会使用本仓库的 `netease-api/` 源码，不再在 Dockerfile 内克隆上游 `v4.35.1`。
