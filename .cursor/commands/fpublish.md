---
name: /fpublish
id: fpublish
category: Workflow
description: 用内网构建农场（192.168.1.19）构建 netease-api 并把官方 server 镜像推 CNB →（可选）首尔 pull + 健康检查
---

# 构建农场发布（music-stack）

镜像构建交给内网构建农场，本机只负责出源码包、递源码、等结果、推送，以及可选的首尔上线。
真正干活的是 `infra/farm-build.sh` 和 `infra/deploy.sh`，本命令规定**什么时候用、怎么确认、失败怎么退**。

触发词：fpublish、用构建农场发布、发版、上线音乐服务。

执行本命令即授权：`git archive` 打源码包、起临时局域网 HTTP、提交农场任务、农场构建/镜像并 `docker push` 到 CNB、SSH 首尔写入 `/srv/music-stack/compose.yaml` 与 `.env`、`docker compose pull/up`、健康检查。**不授权** push 代码、改业务代码、删容器/数据卷、`docker compose down -v`、`docker system prune`。

## 关键约束

- **server 不重新编译**：`server` 是官方镜像，从 `ghcr.io/music-assistant/server:<version>` 拉取后镜像到 CNB。官方 wheel 里有 `app_secrets.json`，源码仓库没有；不要为了改标签从源码构建 server，也不要把 app secrets 提取进仓库。需要自定义 server 时另行设计，而不是在本命令里绕过。
- **netease-api 从本仓库构建**：使用 `deploy/netease-api/Dockerfile`，镜像标签带 `org.opencontainers.image.revision=<git sha>`，农场构建后会硬校验。
- **素材只走局域网**：农场没有本仓库的 GitHub 凭据，所以脚本用 `git archive HEAD` + 本机临时 HTTP 递源码（只打包 `.npmrc`、`netease-api/`、`deploy/netease-api/`、`.dockerignore`）。
- **镜像服务**：农场通过 `llm-proxy.b.nps.qzsyzn.com` 拉取基础镜像和官方 server；CNB 登录由农场 Worker 注入。任务里不要 `docker login`，命令里不要出现密钥。
- **只认已提交内容**：`farm-build.sh` 会拒绝脏工作区和未推送的 HEAD；先提交并 push，再发版。

## 镜像与地址

| 项 | 值 |
|---|---|
| registry | `docker.cnb.cool/qzsyzn/docker` |
| server 镜像 | `music-assistant-server:<VERSION>`、`music-assistant-server:<官方版本>`、`:latest` |
| netease-api 镜像 | `music-assistant-netease-api:<VERSION>`、`:latest` |
| 镜像构建标签 | `org.opencontainers.image.revision=<git sha>`（netease-api）、`org.opencontainers.image.version=<官方版本>`（server） |
| 服务器应用目录 | `/srv/music-stack` |
| 数据目录 | `/srv/music-assistant/data`（不随发布变化） |

`VERSION` 默认是 `YYYYMMDDHHmm`，也支持 `VERSION=... bash infra/farm-build.sh`。
`MUSIC_ASSISTANT_SERVER_VERSION` 默认 `2.11.1`；升级 server 上游时同时更新 `UPSTREAMS.md`、`compose.yaml` 和脚本默认值/环境变量。

## 开始前

```bash
git status --short && git rev-parse --short HEAD
python3 ~/.cursor/skills/build-farm/scripts/bf.py check
ssh -o BatchMode=yes -o ProxyJump=buildfarm seoul true
bash infra/farm-build.sh --dry-run
```

- 工作区干净、`HEAD == origin/main`（远端 GitHub），否则先提交并 push。
- `bf.py check` 退出码 3/4/10 按技能说明处理；农场不可用时不要在本机硬怼。
- 首尔 22 直连常被拦，命令默认带 `-o ProxyJump=buildfarm`。
- 首次或改了 `infra/farm-build.sh` 后，先 `--dry-run` 看生成的农场脚本。

## 流程

```bash
# 只构建推送，打印 VERSION 与 digest
bash infra/farm-build.sh

# 构建 + 镜像 + 首尔上线（推荐一次跑完）
bash infra/farm-build.sh --deploy

# 回滚/重新部署某个已推送的 VERSION
bash infra/deploy.sh <VERSION>
```

长任务请在 DSH 中后台执行或放到独立终端；查看进度：

```bash
python3 ~/.cursor/skills/build-farm/scripts/bf.py progress <id> --watch 60
tail -f /tmp/music-stack-farm-<VERSION>.log
```

阶段：出包 → 提交农场 → 农场构建/推送 netease-api → 农场拉取并镜像 server →（可选）首尔 pull → 切换 → 健康检查。
`bf.py progress` 的 phase：`pending` 排队、`preparing` 准备、`syncing` 同步、`running` 执行、`collecting` 收集。

## 失败处理

- **构建或推送失败**：看 `/tmp/music-stack-farm-<VERSION>.log` 与 `bf.py log <id> --tail 120`；同一个错误不要原样重试超过一次。
- **拉取官方 server 中断**：`farm-build.sh` 内置 4 次 `docker pull` 重试（每次退避 15/30/45 秒），日志里的 `pull retry` 是网络层重试，不要把它当成代码失败；若 4 次都失败，先看 `bf.py log` 的 `short read`/EOF，不要直接换成本地源码构建。
- **农场不可用/令牌问题**：修好 `bf.py check` 再试，不要绕过农场改 Dockerfile。
- **超时**：任务可能还在跑，用 `bf.py status <id>` / `bf.py wait <id>` 接上，**不要重提**；`bf.py cancel` 只能取消排队中的任务。
- **上线失败**：镜像已在 CNB；修好环境后单独跑 `bash infra/deploy.sh <VERSION>`，不要重跑构建。`deploy.sh` 退出 2 表示健康检查未通过，不算上线成功。
- **回滚**：`bash infra/deploy.sh <旧 VERSION>`；数据目录不变。

## 完成报告

```markdown
# fpublish 报告

- 时间：
- 版本：<VERSION>（时间戳 tag）
- 提交：<sha 短>（分支 main）
- 农场任务：<id>；耗时 <n> 分
- 镜像：server <tag/digest> / netease-api <tag/digest>
- 上线：首尔 /srv/music-stack，数据仍挂载 /srv/music-assistant/data
- 健康检查：容器内 8095 / 公网 https://music.aidagarfield.com/ → 200
- 回滚点：<上一个 VERSION>
- 未做 / 注意：按实际输出写，不写没跑过的验证
```
