# Secrets 配置（多 Codeberg 项目共用一座桥）

## GitHub 桥接仓（本仓库）Secrets

| Secret | 用途 |
| --- | --- |
| `CODEBERG_TOKEN` | 默认 Codeberg Token：拉源码 + 写 Release |
| `CODEBERG_TOKEN_<SECRET_KEY>` | 按项目隔离。例如 key=`OVERTHEMOUNTAIN_ZHW_FRONT_REWRITE` → `CODEBERG_TOKEN_OVERTHEMOUNTAIN_ZHW_FRONT_REWRITE` |
| `GITHUB_TOKEN` | 自动注入，用于在本仓创建 GitHub Release 上传产物 |

### Codeberg Token 权限

在 Codeberg → Settings → Applications 创建 Access Token：

- `repository:read`（私有仓拉代码、submodule）
- `repository:write` 或至少能 **创建 Release / 上传附件**

每个 Codeberg 项目可用自己的 token，配到 GitHub 的 `CODEBERG_TOKEN_<KEY>`，触发时带 `secret_key`。

### 示例

项目 A：

- GitHub Secret：`CODEBERG_TOKEN_PROJ_A` = 项目 A 的 token  
- 触发 payload：`"secret_key": "PROJ_A"`

项目 B：

- `CODEBERG_TOKEN_PROJ_B`  
- `"secret_key": "PROJ_B"`

小团队也可所有项目共用一个组织级 `CODEBERG_TOKEN`，`secret_key` 留空。

---

## 各 Codeberg 业务仓 Secrets

复制 `examples/codeberg-trigger.yml` 后配置：

| Secret | 说明 |
| --- | --- |
| `GH_BRIDGE_TOKEN` | GitHub PAT，能对桥接仓 `repository_dispatch` |
| `GH_BRIDGE_OWNER` | 桥接仓 owner |
| `GH_BRIDGE_REPO` | 桥接仓名，如 `codeberg-gh-ci-bridge` |
| `BRIDGE_SECRET_KEY` | 可选，对应 GitHub 上 `CODEBERG_TOKEN_<KEY>` |

### GitHub PAT（给业务仓用）

Fine-grained：

- 仅授权 **桥接仓**
- Permissions：`Contents: Read`，`Actions: Write`（或能触发 workflow / dispatch）

Classic：`repo` + `workflow`（权限面更大，慎用）。

---

## 安全注意

1. **不要**把 Codeberg/GitHub token 放进 `client_payload` 明文长期使用（日志、事件可能可见）。  
2. Token 只放 **Secrets**；payload 只传 `secret_key` 名称。  
3. 桥接仓建议 **private**。  
4. 定期轮换 token。
