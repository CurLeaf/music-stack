# 上游源码与同步

## 当前锁定版本

| 组件 | 目录 | 上游 | 锁定引用 | 上游提交 | 说明 |
|---|---|---|---|---|---|
| Music Assistant server | `server/` | https://github.com/music-assistant/server | `2.11.0` | `dd04057ff91fbfa138bbf52853fe99013a82f65e` | 与 `compose.yaml` 中 GHCR 镜像版本一致 |
| Music Assistant mobile app | `mobile-app/` | https://github.com/music-assistant/mobile-app | `main` | `49174beedf14f4819d8d34d95441d0d288f8e08d` | 2026-12-17 抓取时点 |
| NetEase API | `netease-api/` | https://github.com/Kiranwin/api-enhanced | `v4.35.1` | `e3a1c041b6d32ed23b128bdd3ba9e20b545798b1` | 与镜像 tag `4.35.1` 一致 |

三个上游通过 `git subtree --squash` 导入，因此本仓库保留的是锁定版本的完整文件快照和对应的合成提交，不合并上游的长历史。上游真实 commit 记录在上表。

## 上游 remote

`./scripts/setup-upstreams.sh` 会在本机添加（或更新）以下 remote：

| remote | 上游地址 |
|---|---|
| `upstream-server` | https://github.com/music-assistant/server.git |
| `upstream-mobile-app` | https://github.com/music-assistant/mobile-app.git |
| `upstream-netease-api` | https://github.com/Kiranwin/api-enhanced.git |

这些 remote 只保存在本机 `.git/config`，不会提交到仓库；新设备执行一次初始化脚本即可。

## 拉取上游更新

```bash
# server 可以用 tag、stable 或 dev
./scripts/sync-upstream.sh server 2.11.0

# mobile-app 默认分支 main
./scripts/sync-upstream.sh mobile-app main

# netease-api 用 tag 或 main
./scripts/sync-upstream.sh netease-api v4.35.1
```

脚本实际执行 `git subtree pull --prefix=<组件> <上游 remote> <ref> --squash`。发生冲突时按普通 Git 冲突处理，然后更新 `UPSTREAMS.md` 的锁定版本；涉及线上版本时同时更新 `compose.yaml` 和 `deploy/` 构建文件。

## 向上游提交或重新 fork

一个仓库同时包含三个上游，无法同时保持三个 GitHub fork 关系；这里通过 subtree + upstream remote 保留“从上游同步”的能力。若要向上游提 PR，可以从对应上游重新 fork，再把单个组件拆出来：

```bash
git subtree split --prefix=server -b split/server
# 然后把 split/server 推到对应上游的个人 fork 分支
```
