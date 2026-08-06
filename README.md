# codeberg-gh-ci-bridge

**仓库：** https://github.com/Creteper/codeberg-gh-ci-bridge  

**Codeberg 业务仓 → GitHub Actions 构建 → 回写 Codeberg Release（下载链指向 GitHub）** 的共享桥接仓库。

多个 Codeberg 项目只要配置 token / 触发参数即可复用，无需各自维护一套交叉编译环境。

> 配置步骤（Creteper）：见 [docs/SETUP-Creteper.md](docs/SETUP-Creteper.md)

## 架构

```text
任意 Codeberg 仓库
  │  Secrets: GH_BRIDGE_TOKEN + 触发 workflow
  │  repository_dispatch
  ▼
本仓库 GitHub Actions (bridge.yml)
  │  1. 用 CODEBERG_TOKEN 拉取对应 Codeberg 源码
  │  2. scripts/actions/<action>.sh 构建
  │  3. 上传到「本仓库」GitHub Release
  │  4. 调 Codeberg API 创建 Release，body 内嵌 GitHub 下载链接
  ▼
用户在 Codeberg 看版本说明，点链接从 GitHub 下载安装包
```

## 已内置 action

| action | 说明 |
| --- | --- |
| `hello` | 冒烟测试 |
| `web` | monorepo 内 `zhw-web` |
| `mini-app` | `zhw-mini-app`（默认 mp-alipay） |
| `customer-service` | `zhw-customer-service` Linux Tauri |

新增 action：见 [docs/add-action.md](docs/add-action.md)。

## 快速开始

### 1. 把本仓推到 GitHub（建议 private）

```bash
cd /Users/creteper/projects/codeberg-gh-ci-bridge
git init
git add .
git commit -m "feat: Codeberg ↔ GitHub CI bridge"
# 在 GitHub 建仓后
git remote add origin git@github.com:<YOU>/codeberg-gh-ci-bridge.git
git push -u origin main
```

### 2. 配置 GitHub Secrets

见 [docs/secrets.md](docs/secrets.md)。

最少：

- `CODEBERG_TOKEN`：能读业务仓源码 + 写 Release  

多项目隔离：

- `CODEBERG_TOKEN_PROJ_A` / `CODEBERG_TOKEN_PROJ_B`
- 触发时传 `secret_key: PROJ_A`

### 3. 任意 Codeberg 项目接入

1. 复制 [examples/codeberg-trigger.yml](examples/codeberg-trigger.yml)  
   → 业务仓 `.forgejo/workflows/trigger-gh-bridge.yml`
2. 配置 Secrets：`GH_BRIDGE_TOKEN`、`GH_BRIDGE_OWNER`、`GH_BRIDGE_REPO`
3. 手动 Run，或按 tag 触发

也可在 GitHub 本仓 **Actions → Codeberg Bridge → Run workflow** 手动填 owner/repo/action。

### 4. 本地 curl 触发

```bash
export GH_TOKEN=ghp_xxx
export GH_OWNER=you
export GH_REPO=codeberg-gh-ci-bridge
export CODEBERG_OWNER=OverTheMountain
export CODEBERG_REPO=zhw-front-rewrite
export ACTION=hello
bash examples/curl-dispatch.sh
```

## 目录结构

```text
.github/workflows/bridge.yml   # 唯一入口（dispatch + 手动）
config/actions.json            # action 注册表
scripts/
  run-action.sh                # 按名分发
  publish-codeberg-release.sh  # 收尾写 Codeberg
  actions/*.sh                 # 可插拔构建脚本
  lib/                         # codeberg / github API
examples/                      # 业务仓示例
docs/
```

## 多项目「只填 token」清单

| 位置 | 填什么 |
| --- | --- |
| **GitHub 桥接仓** | 每个业务线一个 `CODEBERG_TOKEN_<KEY>`，或共用 `CODEBERG_TOKEN` |
| **Codeberg 业务仓** | `GH_BRIDGE_TOKEN` + owner/repo；可选 `BRIDGE_SECRET_KEY` |
| **触发 payload** | `action` + `codeberg_owner` + `codeberg_repo` + `source_ref` |

业务仓 **不需要** 再挂 Windows runner 或 Codeberg medium 来打大包。

## 安全

- Token 只放 Secrets，不进 git、不进 `client_payload` 明文  
- 桥接仓建议 private  
- 详见 docs/secrets.md  

## License

私有使用 / UNLICENSED（按你们公司要求自行调整）。
