#!/usr/bin/env bash
# 升级 万象拼音 到最新正式版（或指定版本），保留用户词典、自造词和同步数据。
#
# 行为：
#   1. 解析目标版本（默认：GitHub 最新非预发布 tag），下载对应安装包并计算 SHA-256；
#   2. 用户数据（*.userdb、sync/、installation.yaml、user.yaml）先挪到一边；
#   3. 清空 ~/Library/Rime 后解压新包，再把用户数据挪回（避免旧版本遗留文件干扰）；
#   4. 重新放入本仓库 rime/ 的补丁，更新 lock.json，重新部署。
#
# 用法：
#   scripts/rime-update.sh              # 升到最新正式版
#   scripts/rime-update.sh v18.2.1      # 锁定到指定版本（可用来回退）
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="$repo_root/rime"
lock="$src/lock.json"
RIME_DIR="${RIME_DIR:-$HOME/Library/Rime}"
CACHE_DIR="${RIME_CACHE:-$HOME/Library/Caches/rime-wanxiang}"
DEPLOYER="/Library/Input Methods/Squirrel.app/Contents/MacOS/rime_deployer"
target="${1:-latest}"

die() { printf '错误：%s\n' "$*" >&2; exit 1; }
info() { printf '%s\n' "$*"; }

[ -f "$lock" ] || die "找不到 $lock"
command -v python3 >/dev/null || die "需要 python3"
command -v curl >/dev/null || die "需要 curl"
command -v unzip >/dev/null || die "需要 unzip"

read_lock() {
    python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$lock" "$1"
}

asset="$(read_lock asset)"
old_version="$(read_lock version)"

if [ "$target" = "latest" ]; then
    info "查询 GitHub 最新正式版 …"
    version="$(curl -fsSL 'https://api.github.com/repos/amzxyz/rime-wanxiang/releases?per_page=20' |
        python3 -c 'import json,sys
rs=[r for r in json.load(sys.stdin) if not r["prerelease"] and not r["draft"]]
print(rs[0]["tag_name"] if rs else "")')"
    [ -n "$version" ] || die "没能解析出最新版本（接口限流时可手动指定版本号）"
else
    version="$target"
fi

if [ "$version" = "$old_version" ]; then
    info "已经是 $version；如需强制重装用 scripts/rime-install.sh"
    exit 0
fi

url="https://github.com/amzxyz/rime-wanxiang/releases/download/$version/$asset"
zip="$CACHE_DIR/$version-$asset"
mkdir -p "$CACHE_DIR"
if [ ! -f "$zip" ]; then
    info "下载 $version/$asset …"
    curl -fL --retry 3 --progress-bar -o "$zip.part" "$url"
    mv "$zip.part" "$zip"
fi
sha="$(shasum -a 256 "$zip" | awk '{print $1}')"
size="$(stat -f%z "$zip")"
info "下载完成：$asset $version（sha256 $sha）"

[ -d "$RIME_DIR" ] || die "$RIME_DIR 不存在，请先跑 scripts/rime-install.sh"

stage="$(mktemp -d "${TMPDIR:-/tmp}/rime-userdata.XXXXXX")"
keep_found=0
for p in "$RIME_DIR"/*.userdb "$RIME_DIR"/sync "$RIME_DIR"/installation.yaml "$RIME_DIR"/user.yaml; do
    if [ -e "$p" ]; then
        mv "$p" "$stage"/
        keep_found=1
    fi
done
[ "$keep_found" = 1 ] && info "已暂存用户数据：$(printf '%s ' "$stage"/* | sed "s#$stage/##g")"
rm -rf "$RIME_DIR"
mkdir -p "$RIME_DIR"
unzip -q "$zip" -d "$RIME_DIR"
if [ "$keep_found" = 1 ]; then
    mv "$stage"/* "$RIME_DIR"/
fi
rmdir "$stage"

for f in wanxiang.custom.yaml wanxiang_phrase.custom.yaml default.custom.yaml squirrel.yaml; do
    install -m 0644 "$src/$f" "$RIME_DIR/$f"
done
install -m 0644 "$src/wanxiang_phrase_my.dict.yaml" "$RIME_DIR/wanxiang_phrase_my.dict.yaml"

python3 - "$lock" "$version" "$asset" "$sha" "$size" <<'PY'
import json, sys
path, version, asset, sha, size = sys.argv[1:6]
data = json.load(open(path))
data.update({"version": version, "asset": asset, "sha256": sha, "size": int(size)})
json.dump(data, open(path, "w"), indent=2, ensure_ascii=False)
open(path, "a").write("\n")
PY
info "lock.json 已更新：$old_version → $version"

if [ -x "$DEPLOYER" ]; then
    info "重新部署 …"
    "$DEPLOYER" --build "$RIME_DIR"
    # 同 install：外观必须落到 build/squirrel.yaml，否则候选窗退回内置主题
    mkdir -p "$RIME_DIR/build"
    install -m 0644 "$RIME_DIR/squirrel.yaml" "$RIME_DIR/build/squirrel.yaml"
    killall Squirrel 2>/dev/null || true
    info "升级完成，记得把 rime/lock.json 的改动提交进仓库"
else
    die "找不到 $DEPLOYER：装好鼠鬚管后再部署"
fi
