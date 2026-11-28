#!/usr/bin/env bash
# 生成「New Kitty」「New Neovide」两个小 app 到 ~/Applications。
# 作用：在 Spotlight（Cmd+Space）里输入 new kitty / new neovide 直接**新开一个实例**，
# 而不是把已经开着的窗口调到前台。
#
# 用法：
#   scripts/macos-launchers.sh            # 生成 / 覆盖
#   DEST=~/Applications scripts/macos-launchers.sh
set -euo pipefail

DEST="${DEST:-$HOME/Applications}"

die() { printf '错误：%s\n' "$*" >&2; exit 1; }
info() { printf '%s\n' "$*"; }

command -v osacompile >/dev/null || die "需要 osacompile（macOS 自带，检查 Xcode CLT）"
mkdir -p "$DEST"

# 列表：显示名|要启动的 .app 绝对路径
launchers=(
    "New Kitty|/Applications/kitty.app"
    "New Neovide|/Applications/Neovide.app"
)

for entry in "${launchers[@]}"; do
    name="${entry%%|*}"
    target="${entry#*|}"
    if [ ! -d "$target" ]; then
        info "跳过 $name：找不到 $target"
        continue
    fi
    app="$DEST/$name.app"
    rm -rf "$app"
    # -n 强制新实例：这是「新开」而不是「调到旧窗口」的关键
    osacompile -o "$app" -e "do shell script \"open -n -a '$target'\"" \
        >/dev/null 2>&1 || die "生成 $app 失败"
    info "已生成 $app → open -n -a $target"
done

# 让 Spotlight / Launchpad 尽快看到新 app（失败不影响使用）
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
    -f "$DEST" >/dev/null 2>&1 || true

info "完成。Cmd+Space 后输入 new kitty 或 new neovide 即可新开实例。"
