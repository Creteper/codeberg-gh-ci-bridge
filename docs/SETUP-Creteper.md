# 配置清单（Creteper / OverTheMountain）

桥接仓：https://github.com/Creteper/codeberg-gh-ci-bridge  

## 你需要准备的两样 Token

### A. Codeberg Access Token → 写到 **GitHub** Secrets

用途：桥接在 GitHub 上跑时，**拉 Codeberg 源码 + 创建 Codeberg Release**。

1. 打开：https://codeberg.org/user/settings/applications  
2. 生成 Access Token，建议名称：`gh-ci-bridge`  
3. 权限至少包含：
   - 读私有仓库
   - 写仓库 / 管理 Release（能创建 release）
4. 复制 token（只显示一次）

在本机执行（会交互粘贴，**不要发给聊天**）：

```bash
gh secret set CODEBERG_TOKEN -R Creteper/codeberg-gh-ci-bridge
# 粘贴 Codeberg token 后回车
```

若只要某个仓隔离，可另设：

```bash
gh secret set CODEBERG_TOKEN_OVERTHEMOUNTAIN_ZHW_FRONT_REWRITE -R Creteper/codeberg-gh-ci-bridge
```

触发时 `secret_key=OVERTHEMOUNTAIN_ZHW_FRONT_REWRITE`。

---

### B. GitHub PAT → 写到 **Codeberg** Secrets（可选，用于 Codeberg 一键触发）

用途：Codeberg 上的 workflow **调用** `repository_dispatch` 打到本桥接仓。

1. 打开：https://github.com/settings/tokens?type=beta （Fine-grained）  
   或 classic：https://github.com/settings/tokens  
2. Fine-grained 推荐：
   - Resource owner: **Creteper**
   - Only select repository: **codeberg-gh-ci-bridge**
   - Permissions:
     - **Contents**: Read
     - **Metadata**: Read
     - **Actions**: Read/Write（若列表无 Write，用 classic `repo` + `workflow`）
3. 生成后复制

到 **Codeberg 业务仓**（如 `OverTheMountain/zhw-front-rewrite`）：

Settings → Actions → Secrets（或仓库 Secrets）新增：

| Name | Value |
| --- | --- |
| `GH_BRIDGE_TOKEN` | 上面的 GitHub PAT |
| `GH_BRIDGE_OWNER` | `Creteper` |
| `GH_BRIDGE_REPO` | `codeberg-gh-ci-bridge` |
| `BRIDGE_SECRET_KEY` | （可选）空 或 `OVERTHEMOUNTAIN_ZHW_FRONT_REWRITE` |

没有 Codeberg Actions runner 时，可先不用 B，只用下面「手动触发」。

---

## 不配 B 也能先测：GitHub 网页手动跑

1. 确认已配置 Secret **A：`CODEBERG_TOKEN`**
2. 打开：  
   https://github.com/Creteper/codeberg-gh-ci-bridge/actions/workflows/bridge.yml  
3. **Run workflow**，填写例如：

| 字段 | 冒烟 hello | 真构建 web |
| --- | --- | --- |
| action | `hello` | `web` |
| codeberg_host | `codeberg.org` | 同左 |
| codeberg_owner | 你的 Codeberg 用户/组织 | 如 `OverTheMountain` |
| codeberg_repo | 任意有权限的仓 | `zhw-front-rewrite` |
| source_ref | `main` | `main` |
| secret_key | 空 | 空或对应 KEY |
| prerelease | true | false |

4. 跑完检查：
   - 本仓 **GitHub Releases** 是否有产物  
   - Codeberg 对应仓 **Releases** 是否出现说明 + GitHub 下载链接  

---

## 本地 curl 触发（有 GitHub PAT 时）

```bash
export GH_TOKEN='github_pat_或_ghp_...'   # 能 dispatch 本仓
export GH_OWNER=Creteper
export GH_REPO=codeberg-gh-ci-bridge
export CODEBERG_OWNER=OverTheMountain
export CODEBERG_REPO=zhw-front-rewrite
export ACTION=hello
bash examples/curl-dispatch.sh
```

---

## 配置完成后的验收顺序

1. [ ] `gh secret list -R Creteper/codeberg-gh-ci-bridge` 能看到 `CODEBERG_TOKEN`  
2. [ ] Actions 手动 `hello` 成功  
3. [ ] Codeberg 上出现 hello 相关 Release（或至少 GitHub Release 有 hello.txt）  
4. [ ] 再跑 `web` / `customer-service`  
5. [ ] （可选）Codeberg 侧 Secrets + `trigger-gh-bridge.yml` 一键触发  

---

## 把 Token 交给助手代填时

**不要**在聊天里直接贴完整 token。可二选一：

1. 你自己在终端执行上面的 `gh secret set ...`  
2. 或说「我已 export 好环境变量」，助手只跑：

```bash
# 你在本地先：export CODEBERG_TOKEN='...'
printenv CODEBERG_TOKEN | gh secret set CODEBERG_TOKEN -R Creteper/codeberg-gh-ci-bridge
```
