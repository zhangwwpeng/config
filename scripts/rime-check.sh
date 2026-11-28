#!/usr/bin/env bash
# Rime 体检：核对版本、补丁一致性、外观文件、语法模型、部署产物和最近的报错。
# 只读，不改任何文件。有问题时退出码非 0。
set -euo pipefail

# shellcheck source=rime-lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/rime-lib.sh"

rime_need_tools
[ -d "$RIME_DIR" ] || rime_die "$RIME_DIR 不存在，先跑 scripts/rime-install.sh"

problems=0
ok() { printf '  ✓ %s\n' "$*"; }
bad() {
    printf '  ✗ %s\n' "$*"
    problems=$((problems + 1))
}

printf 'Rime 体检：%s\n' "$RIME_DIR"

# 1. 版本
want="$(rime_lock_get version)"
want="${want#v}"
have="$(cat "$RIME_DIR/version.txt" 2>/dev/null || true)"
[ -n "$have" ] || have="?"
if [ "$want" = "$have" ]; then
    ok "万象版本 $have 与 lock.json 一致"
else
    bad "版本不符：已装 $have，lock.json 锁定 $want（make rime-update 升，或改 lock.json）"
fi

# 2. 补丁文件
patches=(wanxiang.custom.yaml wanxiang_phrase.custom.yaml default.custom.yaml squirrel.yaml wanxiang_algebra_my.yaml wanxiang_phrase_my.dict.yaml)
stale=""
for f in "${patches[@]}"; do
    diff -q "$RIME_SOURCE/$f" "$RIME_DIR/$f" >/dev/null 2>&1 || stale="$stale $f"
done
if [ -z "$stale" ]; then
    ok "补丁文件与仓库一致（共 ${#patches[@]} 个）"
else
    bad "补丁未同步或缺失：$stale（跑 make rime-deploy）"
fi

# 3. 外观文件（Squirrel 只读 build/ 里那份）
if [ ! -f "$RIME_DIR/build/squirrel.yaml" ]; then
    bad "缺 build/squirrel.yaml：候选窗会退回内置主题（跑 make rime-deploy）"
elif diff -q "$RIME_DIR/squirrel.yaml" "$RIME_DIR/build/squirrel.yaml" >/dev/null 2>&1; then
    ok "外观文件 build/squirrel.yaml 在位且与 squirrel.yaml 一致"
else
    bad "build/squirrel.yaml 与 squirrel.yaml 不一致（跑 make rime-deploy）"
fi

# 4. 语法模型
n="$(rime_model_count)"
i=0
while [ "$i" -lt "$n" ]; do
    name="$(rime_model_get "$i" name)"
    size="$(rime_model_get "$i" size)"
    i=$((i + 1))
    [ -n "$name" ] || continue
    if [ ! -f "$RIME_DIR/$name" ]; then
        bad "缺语法模型 $name（跑 make rime-model）"
        continue
    fi
    have_size="$(stat -f%z "$RIME_DIR/$name")"
    if [ "$have_size" = "$size" ]; then
        ok "语法模型 $name 在位（$((have_size / 1048576)) MB）"
    else
        bad "语法模型 $name 大小不符（$have_size vs $size），可能下载不完整"
    fi
done

# 5. 部署产物
if [ -f "$RIME_DIR/build/wanxiang.prism.bin" ] && [ -f "$RIME_DIR/build/default.yaml" ]; then
    ok "部署产物在位（wanxiang.prism.bin、default.yaml）"
else
    bad "部署产物缺失（跑 make rime-deploy）"
fi

# 6. 最近一次 Squirrel 报错
log_dir="${TMPDIR:-/tmp}/rime.squirrel"
err=""
for f in "$log_dir"/rime.squirrel.*.ERROR.*; do
    [ -e "$f" ] || continue
    if [ -z "$err" ] || [ "$f" -nt "$err" ]; then
        err="$f"
    fi
done
if [ -z "$err" ]; then
    ok "Squirrel 没有 ERROR 日志"
else
    newer=""
    if [ -f "$RIME_DIR/build/wanxiang.prism.bin" ] && [ "$err" -nt "$RIME_DIR/build/wanxiang.prism.bin" ]; then
        newer="$(grep -c '^E' "$err" 2>/dev/null || true)"
    fi
    if [ -n "$newer" ] && [ "$newer" != 0 ]; then
        bad "最近一次部署后 Squirrel 记了 $newer 条错误：$(basename "$err")（tail 看详情）"
    else
        ok "最近一次部署后没有新的 ERROR"
    fi
fi

printf '\n'
if [ "$problems" = 0 ]; then
    printf '全部正常。\n'
else
    printf '有 %s 处需要处理（上面标 ✗ 的）。\n' "$problems"
    exit 1
fi
