#!/usr/bin/env bash
# Rime（万象拼音）安装/升级脚本的公共函数。由 rime-install.sh / rime-update.sh / rime-model.sh source，不单独执行。

: "${RIME_DIR:=$HOME/Library/Rime}"
: "${RIME_CACHE:=$HOME/Library/Caches/rime-wanxiang}"
: "${RIME_SKIP_MODEL:=0}"

RIME_DEPLOYER="/Library/Input Methods/Squirrel.app/Contents/MacOS/rime_deployer"
RIME_SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../rime" && pwd)"
RIME_LOCK="$RIME_SOURCE/lock.json"

rime_die() { printf '错误：%s\n' "$*" >&2; exit 1; }
rime_info() { printf '%s\n' "$*"; }

rime_need_tools() {
    command -v python3 >/dev/null || rime_die "需要 python3 读取 lock.json"
    command -v curl >/dev/null || rime_die "需要 curl"
    command -v unzip >/dev/null || rime_die "需要 unzip"
    [ -f "$RIME_LOCK" ] || rime_die "找不到 $RIME_LOCK"
}

rime_lock_get() {
    python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$RIME_LOCK" "$1"
}

rime_model_count() {
    python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1])).get("models", [])))' "$RIME_LOCK"
}

rime_model_get() { # 索引 字段
    python3 -c 'import json,sys
m = json.load(open(sys.argv[1]))["models"][int(sys.argv[2])]
print(m.get(sys.argv[3], ""))' "$RIME_LOCK" "$1" "$2"
}

# 下载到缓存并按 lock.json 的 SHA-256 校验；sha 为空时只下载不校验。
rime_fetch() { # url 目标文件 sha256
    local url="$1" dest="$2" sha="$3"
    if [ ! -f "$dest" ]; then
        rime_info "下载 $(basename "$dest") …"
        curl -fL --retry 3 --progress-bar -o "$dest.part" "$url"
        mv "$dest.part" "$dest"
    else
        rime_info "使用缓存 $dest"
    fi
    if [ -n "$sha" ]; then
        printf '%s  %s\n' "$sha" "$dest" | shasum -a 256 -c - >/dev/null || rime_die "SHA-256 不匹配：$dest（删掉重下）"
        rime_info "校验通过：$(basename "$dest")"
    fi
}

# 把本仓库 rime/ 里的补丁放进用户目录（覆盖同名文件）。
rime_copy_patches() {
    local f
    for f in wanxiang.custom.yaml wanxiang_phrase.custom.yaml default.custom.yaml squirrel.yaml wanxiang_algebra_my.yaml; do
        install -m 0644 "$RIME_SOURCE/$f" "$RIME_DIR/$f"
    done
    install -m 0644 "$RIME_SOURCE/wanxiang_phrase_my.dict.yaml" "$RIME_DIR/wanxiang_phrase_my.dict.yaml"
    rime_info "已放入本仓库补丁：wanxiang.custom.yaml、wanxiang_phrase.custom.yaml、default.custom.yaml、squirrel.yaml、wanxiang_algebra_my.yaml、wanxiang_phrase_my.dict.yaml"
}

# 下载并安装 lock.json 里列出的语法模型（体积大，可用 RIME_SKIP_MODEL=1 跳过）。
rime_install_models() {
    local n i name url sha dest
    n="$(rime_model_count)"
    if [ "$n" = 0 ]; then
        return 0
    fi
    if [ "$RIME_SKIP_MODEL" = 1 ]; then
        rime_info "跳过语法模型下载（RIME_SKIP_MODEL=1）；缺少模型时输入可用，但没有整句上下文排序"
        return 0
    fi
    for i in $(seq 0 $((n - 1))); do
        name="$(rime_model_get "$i" name)"
        url="$(rime_model_get "$i" url)"
        sha="$(rime_model_get "$i" sha256)"
        dest="$RIME_CACHE/$name"
        rime_fetch "$url" "$dest" "$sha"
        install -m 0644 "$dest" "$RIME_DIR/$name"
        rime_info "已安装语法模型：$name"
    done
}

# 重新部署。Squirrel 只从 build/squirrel.yaml 读外观，部署器不编译它，所以这里补一份；
# 缺了它候选窗会退回内置主题（颜色、字体、边框宽度全变）。
rime_deploy() {
    [ -x "$RIME_DEPLOYER" ] || rime_die "找不到 $RIME_DEPLOYER：先 brew install --cask squirrel"
    rime_info "重新部署 …"
    "$RIME_DEPLOYER" --build "$RIME_DIR"
    mkdir -p "$RIME_DIR/build"
    install -m 0644 "$RIME_DIR/squirrel.yaml" "$RIME_DIR/build/squirrel.yaml"
    killall Squirrel 2>/dev/null || true
}
