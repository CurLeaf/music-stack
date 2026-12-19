# Music Stack

个人音乐服务的一体化源码仓库：把 Music Assistant server、移动客户端、网易云 API 和首尔部署配置放在同一个地址下，方便多设备开发和协同工作。

- 唯一仓库：[CurLeaf/music-stack](https://github.com/CurLeaf/music-stack)
- 默认分支：`main`
- 运行数据、Cookie、数据库、日志和密钥不入库；首尔线上数据仍在服务器的 `/srv/music-assistant/data`

## 目录

| 路径 | 内容 | 上游 |
|---|---|---|
| `server/` | Music Assistant server | [music-assistant/server](https://github.com/music-assistant/server) |
| `mobile-app/` | Music Assistant 移动客户端 | [music-assistant/mobile-app](https://github.com/music-assistant/mobile-app) |
| `netease-api/` | 网易云音乐 API | [Kiranwin/api-enhanced](https://github.com/Kiranwin/api-enhanced) |
| `deploy/` | 首尔部署说明与网易云 API 镜像构建文件 | 本仓库维护 |
| `compose.yaml` | 首尔统一部署定义 | 本仓库维护 |
| `scripts/` | 上游 remote 初始化与同步脚本 | 本仓库维护 |
| `UPSTREAMS.md` | 锁定版本、上游地址和同步方式 | 本仓库维护 |

三个上游源码通过 `git subtree --squash` 导入，仓库内不保留嵌套 `.git`；当前锁定的上游提交记录在 [UPSTREAMS.md](UPSTREAMS.md)。日常开发直接在本仓库提交；需要同步上游时使用 `scripts/sync-upstream.sh`。

## 多设备工作流

```bash
git clone git@github.com:CurLeaf/music-stack.git
cd music-stack
./scripts/setup-upstreams.sh   # 仅添加三个上游 remote，方便后续同步
```

之后正常 `git pull`、开分支、提交、推送即可。各设备只需要这一个仓库地址；上游同步和提取单个组件的方法见 [UPSTREAMS.md](UPSTREAMS.md)。

## 首尔部署

- 反向代理：`music.aidagarfield.com` 由首尔机器上的 xiaoji Caddy 转发到 `172.19.0.1:8095`。Caddy 配置归属 `/srv/xiaoji/infra/Caddyfile`，本仓库不重复保存。
- 统一部署定义：[compose.yaml](compose.yaml)。`netease-api` 镜像直接使用本仓库 `netease-api/` 源码构建，不再在 Dockerfile 中 clone 上游。
- 当前线上在切换前仍使用旧的 `/srv/music-assistant` 部署文件；数据目录保持 `/srv/music-assistant/data`。切换步骤见 [deploy/README.md](deploy/README.md)，切换前请先备份。

## 仓库约定

- 不提交 `.env`、Cookie、数据库、日志或密钥；`/.env` 和 `/data/` 已忽略。
- 不在组件目录重新初始化 `.git`；一套仓库、一个远端地址。
- 升级上游组件或发布版本时，同时更新 [UPSTREAMS.md](UPSTREAMS.md) 和 `compose.yaml` 中的版本号。
