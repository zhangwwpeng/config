#!/usr/bin/env bash
# 安装 / 重装 万象拼音 到 ~/Library/Rime。
#
# 行为：
#   1. 按 rime/lock.json 固定的版本和 SHA-256 下载官方安装包（缓存在 ~/Library/Caches/rime-wanxiang）；
#   2. 把现有 ~/Library/Rime 整个改名备份，再解压新包（不做合并，保证干净）；
#   3. 下载语法模型（约 390 MB；RIME_SKIP_MODEL=1 可跳过）；
#   4. 把本仓库 rime/ 里的补丁放进 ~/Library/Rime；
#   5. 调鼠鬚管的 rime_deployer 重新部署。
#
# 用法：
#   scripts/rime-install.sh                    # 装 lock.json 里锁定的版本 + 模型
#   RIME_SKIP_MODEL=1 scripts/rime-install.sh  # 不下载 390 MB 语法模型
#   RIME_DIR=/path scripts/rime-install.sh     # 装到别处（调试用）
set -euo pipefail

# shellcheck source=rime-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/rime-lib.sh"

rime_need_tools

version="$(rime_lock_get version)"
asset="$(rime_lock_get asset)"
sha="$(rime_lock_get sha256)"
url="https://github.com/amzxyz/rime-wanxiang/releases/download/$version/$asset"
zip="$RIME_CACHE/$version-$asset"

mkdir -p "$RIME_CACHE"
rime_fetch "$url" "$zip" "$sha"

if [ -d "$RIME_DIR" ] && [ -n "$(ls -A "$RIME_DIR" 2>/dev/null)" ]; then
    backup="$RIME_DIR.bak-$(date +%Y%m%d-%H%M%S)"
    mv "$RIME_DIR" "$backup"
    rime_info "旧配置已整体备份到 $backup（回滚：rm -rf \"$RIME_DIR\" && mv \"$backup\" \"$RIME_DIR\"）"
fi
mkdir -p "$RIME_DIR"
unzip -q "$zip" -d "$RIME_DIR"
rime_info "已解压 $asset ($version) 到 $RIME_DIR"

rime_install_models
rime_copy_patches
rime_deploy

rime_info "部署完成（鼠鬚管已重启，切到中文输入法即可试用）"
