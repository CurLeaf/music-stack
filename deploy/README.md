# 首尔部署

## 结构

- 应用目录：`/srv/music-stack`（`compose.yaml` + `.env`，由 `infra/deploy.sh` 写入）
- 数据目录：`/srv/music-assistant/data`（容器挂载，发布不改变）
- 容器：`music-assistant-server`（官方镜像的 CNB 镜像）和 `music-assistant-netease-api`（本仓库源码构建）
- 反向代理：`/srv/xiaoji/infra/Caddyfile` 中的 `music.aidagarfield.com` → `172.19.0.1:8095`
- 旧部署目录：`/srv/music-assistant`（旧 compose / netease-api 构建文件留作回滚参考，首次成功后不要误删 `data/`）

## 发布

日常发布走构建农场，见 [`.cursor/commands/fpublish.md`](../.cursor/commands/fpublish.md)：

```bash
bash infra/farm-build.sh --deploy
```

构建农场会：

1. 用本仓库 `netease-api/` 源码和 `deploy/netease-api/Dockerfile` 构建镜像；
2. 拉取官方 `ghcr.io/music-assistant/server:<version>` 并镜像为 CNB 标签（不源码自建）；
3. 推送 `docker.cnb.cool/qzsyzn/docker/music-assistant-{server,netease-api}:<VERSION>`；
4. 首尔从 CNB 拉取镜像，写入 `/srv/music-stack/.env`，重启 compose，检查 8095 与公网健康状态。

## 回滚

镜像按 `VERSION` 时间戳保留在 CNB：

```bash
bash infra/deploy.sh <旧 VERSION>
```

回滚只切换镜像标签，`/srv/music-assistant/data` 不动。旧 `/srv/music-assistant/compose.yaml` 只是迁移前历史，不再作为日常发布入口。
