# 新增一个可调用的 Action

其它 Codeberg 项目共用本桥时，只需调用已有 `action` 名；扩展能力时按下面加脚本。

## 步骤

### 1. 写脚本

创建 `scripts/actions/<name>.sh`：

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="${BRIDGE_ROOT}"
source "$ROOT/scripts/lib/common.sh"
source "$ROOT/scripts/lib/github_release.sh"

# 1) 用 CODEBERG_* 与 resolve_codeberg_token 拉源码
# 2) 构建，产物放到 $(bridge_artifacts_dir)
# 3) 调用 github_create_release_with_assets
#    会写 artifacts/.gh-assets.md 等，供收尾写 Codeberg
```

约定环境变量（workflow 已注入）：

| 变量 | 含义 |
| --- | --- |
| `CODEBERG_HOST` / `OWNER` / `REPO` | 源码仓 |
| `SOURCE_REF` | 分支或 tag |
| `VERSION` | 可选版本 |
| `CODEBERG_TOKEN` | 已解析好的 token |
| `BRIDGE_ARTIFACTS_DIR` | 产物目录 |

### 2. 登记

编辑 `config/actions.json` 增加条目。

### 3. 挂到入口

编辑 `.github/workflows/bridge.yml`：

- `workflow_dispatch.inputs.action.options` 增加 `<name>`

### 4. 提交推送

之后任意 Codeberg 仓：

```json
"client_payload": { "action": "<name>", "codeberg_owner": "...", "codeberg_repo": "...", ... }
```

## 不要做

- 不要在脚本里写死某个 Codeberg 仓地址（用环境变量）。  
- 不要 `docker system prune` 之类破坏 runner。  
- 大文件优先只上传 **GitHub Release**；Codeberg 正文放链接。
