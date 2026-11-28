#!/usr/bin/env bash
# 只下载并安装 lock.json 里的语法模型（万象的 wanxiang-lts-zh-hans.gram 约 390 MB），
# 不动词库、方案和用户数据。装完后重新部署一次。
#
# 用法：
#   scripts/rime-model.sh              # 缺什么补什么（已有则只校验）
#   scripts/rime-model.sh --check      # 只检查是否已安装，不下载
set -euo pipefail

# shellcheck source=rime-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/rime-lib.sh"

rime_need_tools

if [ "${1:-}" = "--check" ]; then
    n="$(rime_model_count)"
    for i in $(seq 0 $((n - 1))); do
        name="$(rime_model_get "$i" name)"
        size="$(rime_model_get "$i" size)"
        if [ -f "$RIME_DIR/$name" ]; then
            rime_info "已安装：$name（$(du -h "$RIME_DIR/$name" | cut -f1)）"
        else
            rime_info "缺失：$name（约 $((size / 1048576)) MB）"
        fi
    done
    exit 0
fi

[ -d "$RIME_DIR" ] || rime_die "$RIME_DIR 不存在，请先跑 scripts/rime-install.sh"

RIME_SKIP_MODEL=0
rime_install_models
rime_deploy
rime_info "语法模型就绪"
