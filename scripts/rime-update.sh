#!/usr/bin/env bash
# 升级 万象拼音 到最新正式版（或指定版本），保留用户词典、自造词和同步数据。
#
# 行为：
#   1. 解析目标版本（默认：GitHub 最新非预发布 tag），下载安装包并计算 SHA-256；
#   2. 用户数据（*.userdb、sync/、installation.yaml、user.yaml）先挪到一边；
#   3. 清空 ~/Library/Rime 后解压新包，再把用户数据挪回（避免旧版本遗留文件干扰）；
#   4. 安装 lock.json 里的语法模型（RIME_SKIP_MODEL=1 跳过）；
#   5. 重新放入本仓库 rime/ 的补丁，回写 lock.json，重新部署。
#
# 用法：
#   scripts/rime-update.sh              # 升到最新正式版
#   scripts/rime-update.sh v18.2.1      # 锁定到指定版本（也能用来回退）
set -euo pipefail

# shellcheck source=rime-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/rime-lib.sh"

rime_need_tools

target="${1:-latest}"
asset="$(rime_lock_get asset)"
old_version="$(rime_lock_get version)"

if [ "$target" = "latest" ]; then
    rime_info "查询 GitHub 最新正式版 …"
    version="$(curl -fsSL 'https://api.github.com/repos/amzxyz/rime-wanxiang/releases?per_page=20' |
        python3 -c 'import json,sys
rs=[r for r in json.load(sys.stdin) if not r["prerelease"] and not r["draft"]]
print(rs[0]["tag_name"] if rs else "")')"
    [ -n "$version" ] || rime_die "没能解析出最新版本（接口限流时可手动指定版本号）"
else
    version="$target"
fi

if [ "$version" = "$old_version" ]; then
    rime_info "已经是 $version；如需强制重装用 scripts/rime-install.sh"
    exit 0
fi

url="https://github.com/amzxyz/rime-wanxiang/releases/download/$version/$asset"
zip="$RIME_CACHE/$version-$asset"
mkdir -p "$RIME_CACHE"
rime_fetch "$url" "$zip" ""
sha="$(shasum -a 256 "$zip" | awk '{print $1}')"
size="$(stat -f%z "$zip")"
rime_info "下载完成：$asset $version（sha256 $sha）"

[ -d "$RIME_DIR" ] || rime_die "$RIME_DIR 不存在，请先跑 scripts/rime-install.sh"

stage="$(mktemp -d "${TMPDIR:-/tmp}/rime-userdata.XXXXXX")"
keep_found=0
for p in "$RIME_DIR"/*.userdb "$RIME_DIR"/sync "$RIME_DIR"/installation.yaml "$RIME_DIR"/user.yaml; do
    if [ -e "$p" ]; then
        mv "$p" "$stage"/
        keep_found=1
    fi
done
[ "$keep_found" = 1 ] && rime_info "已暂存用户数据：$(printf '%s ' "$stage"/* | sed "s#$stage/##g")"
rm -rf "$RIME_DIR"
mkdir -p "$RIME_DIR"
unzip -q "$zip" -d "$RIME_DIR"
if [ "$keep_found" = 1 ]; then
    mv "$stage"/* "$RIME_DIR"/
fi
rmdir "$stage"

rime_install_models
rime_copy_patches

python3 - "$RIME_LOCK" "$version" "$asset" "$sha" "$size" <<'PY'
import json, sys
path, version, asset, sha, size = sys.argv[1:6]
data = json.load(open(path))
data.update({"version": version, "asset": asset, "sha256": sha, "size": int(size)})
json.dump(data, open(path, "w"), indent=2, ensure_ascii=False)
open(path, "a").write("\n")
PY
rime_info "lock.json 已更新：$old_version → $version"

rime_deploy
rime_info "升级完成，记得把 rime/lock.json 的改动提交进仓库"
