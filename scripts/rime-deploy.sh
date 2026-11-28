#!/usr/bin/env bash
# 只把本仓库 rime/ 的补丁放进 ~/Library/Rime 并重新部署（不下载词库、不动用户数据）。
# 改完 rime/*.yaml 想立刻看效果时用这个，比 make rime 快得多。
set -euo pipefail

# shellcheck source=rime-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/rime-lib.sh"

rime_need_tools
[ -d "$RIME_DIR" ] || rime_die "$RIME_DIR 不存在，请先跑 scripts/rime-install.sh"

rime_copy_patches
rime_deploy
rime_info "补丁已生效（鼠鬚管已重启）"
