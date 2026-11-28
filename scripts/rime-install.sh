#!/usr/bin/env bash
# 安装 / 重装 万象拼音 到 ~/Library/Rime。
#
# 行为：
#   1. 按 rime/lock.json 固定的版本和 SHA-256 下载官方安装包（缓存在 ~/Library/Caches/rime-wanxiang）；
#   2. 把现有 ~/Library/Rime 整个改名备份，再解压新包（不做合并，保证干净）；
#   3. 把本仓库 rime/ 里的补丁放进 ~/Library/Rime；
#   4. 调鼠鬚管的 rime_deployer 重新部署。
#
# 用法：
#   scripts/rime-install.sh          # 装 lock.json 里锁定的版本
#   RIME_DIR=/path scripts/rime-install.sh
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="$repo_root/rime"
lock="$src/lock.json"
RIME_DIR="${RIME_DIR:-$HOME/Library/Rime}"
CACHE_DIR="${RIME_CACHE:-$HOME/Library/Caches/rime-wanxiang}"
DEPLOYER="/Library/Input Methods/Squirrel.app/Contents/MacOS/rime_deployer"

die() { printf '错误：%s\n' "$*" >&2; exit 1; }
info() { printf '%s\n' "$*"; }

[ -f "$lock" ] || die "找不到 $lock"
command -v python3 >/dev/null || die "需要 python3 读取 lock.json"
command -v curl >/dev/null || die "需要 curl"
command -v unzip >/dev/null || die "需要 unzip"

read_lock() {
    python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$lock" "$1"
}

version="$(read_lock version)"
asset="$(read_lock asset)"
sha="$(read_lock sha256)"
url="https://github.com/amzxyz/rime-wanxiang/releases/download/$version/$asset"
zip="$CACHE_DIR/$version-$asset"

mkdir -p "$CACHE_DIR"
if [ ! -f "$zip" ]; then
    info "下载 $version/$asset …"
    curl -fL --retry 3 --progress-bar -o "$zip.part" "$url"
    mv "$zip.part" "$zip"
else
    info "使用缓存 $zip"
fi
printf '%s  %s\n' "$sha" "$zip" | shasum -a 256 -c - >/dev/null || die "SHA-256 不匹配：$zip（删掉重下）"
info "校验通过：$asset ($version)"

if [ -d "$RIME_DIR" ] && [ -n "$(ls -A "$RIME_DIR" 2>/dev/null)" ]; then
    backup="$RIME_DIR.bak-$(date +%Y%m%d-%H%M%S)"
    mv "$RIME_DIR" "$backup"
    info "旧配置已整体备份到 $backup（回滚：rm -rf \"$RIME_DIR\" && mv \"$backup\" \"$RIME_DIR\"）"
fi
mkdir -p "$RIME_DIR"
unzip -q "$zip" -d "$RIME_DIR"
info "已解压到 $RIME_DIR"

for f in wanxiang.custom.yaml wanxiang_phrase.custom.yaml default.custom.yaml squirrel.yaml; do
    install -m 0644 "$src/$f" "$RIME_DIR/$f"
done
install -m 0644 "$src/wanxiang_phrase_my.dict.yaml" "$RIME_DIR/wanxiang_phrase_my.dict.yaml"
info "已放入本仓库补丁：wanxiang.custom.yaml、wanxiang_phrase.custom.yaml、default.custom.yaml、squirrel.yaml、wanxiang_phrase_my.dict.yaml"

if [ -x "$DEPLOYER" ]; then
    info "重新部署 …"
    "$DEPLOYER" --build "$RIME_DIR"
    # Squirrel 只从 build/squirrel.yaml 读外观配置，部署器不会自动编译它；
    # 缺这个文件时候选窗会退回内置主题（颜色、字体、边框宽度全变）。
    mkdir -p "$RIME_DIR/build"
    install -m 0644 "$RIME_DIR/squirrel.yaml" "$RIME_DIR/build/squirrel.yaml"
    killall Squirrel 2>/dev/null || true
    info "部署完成（鼠鬚管已重启，切到中文输入法即可试用）"
else
    die "找不到 $DEPLOYER：先装鼠鬚管（brew install --cask squirrel），或手动在输入法菜单里重新部署"
fi
