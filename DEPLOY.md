# 部署指南

本仓库是配置的唯一修改源。部署 = 用仓库内容覆盖本机目标路径，不是符号链接，也不做自动备份；回滚依赖 Git。

## 前提

- macOS（Apple Silicon）+ Homebrew。
- `rsync`、`neovim`：`brew install rsync neovim`。
- 需要 GUI 时另装：Kitty、Neovide、Karabiner-Elements、SketchyBar。
- 字体：`Iosevka`、`LXGW WenKai Mono`（Kitty/Neovide）、`Hack Nerd Font`（SketchyBar）。
- Neovim 0.13+（brew 稳定版），配置使用 `vim.pack.add()`，0.11/0.12 无法完整工作。

## 首次部署

```bash
git clone <repo> ~/workspace/config
cd ~/workspace/config
make -n install   # 先预览将执行的命令
make              # 等同 make install
```

`make install` 依次执行 `config`、`dotfiles`、`agy`、`omp`、`maki`、`bin`。

## 路径映射

| 仓库路径 | 目标路径 | 部署方式 |
|---|---|---|
| `bettercmdtab/` | `~/.config/bettercmdtab` | `rsync --delete` |
| `git/` | `~/.config/git` | `rsync --delete` |
| `karabiner/` | `~/.config/karabiner` | `rsync --delete` |
| `kitty/` | `~/.config/kitty` | `rsync --delete` |
| `neovide/` | `~/.config/neovide` | `rsync --delete` |
| `nvim/` | `~/.config/nvim` | `rsync --delete` |
| `sketchybar/` | `~/.config/sketchybar` | `rsync --delete` |
| `.common_sh`、`.zshrc`、`.bashrc` | `~/` | `install -m 0644` |
| `agy/settings.json` | `~/.gemini/antigravity-cli/` | `install -m 0600` |
| `agy/title.sh` | `~/.gemini/antigravity-cli/` | `install -m 0755` |
| `agy/hooks.json` | `~/.gemini/config/` | `install -m 0644` |
| `agy/mcp_config.json` | `~/.gemini/config/` | `install -m 0644` |
| `omp/config.yml`、`models.yml` | `~/.omp/agent/` | `install -m 0600` |
| `omp/mcp.json` | `~/.omp/agent/` | `install -m 0644` |
| `omp/themes/` | `~/.omp/agent/themes/` | `rsync --delete` |
| `omp/extensions/` | `~/.omp/agent/extensions/` | `rsync --delete`（保留 herdr 管理的 `herdr-omp-agent-state.ts`） |
| `maki/AGENTS.md`、`init.lua`、`mcp.toml`、`plugin.toml`、`providers.toml` | `~/.config/maki/` | `install -m 0644` |
| `maki/pack-lock.json`、`permissions.toml` | `~/.config/maki/` | `install -m 0600` |
| `maki/lua/`、`maki/themes/` | `~/.config/maki/lua/`、`themes/` | `rsync --delete` |
| `bin/ai-session` | `~/.local/bin/ai-session` | `install -m 0755` |
| `rime/*.custom.yaml`、`rime/squirrel.yaml`、`rime/wanxiang_phrase_my.dict.yaml` | `~/Library/Rime/` | `install -m 0644`（上游安装包由 `make rime` 下载，见 [rime/README.md](rime/README.md)） |

`~/.config/omp/`（`role.md`、`extensions/kitty-pool.ts`、`extensions/neovide.ts`）不归本仓库管，由
[kitty-omp-pool](https://github.com/zhangwwpeng/kitty-omp-pool) 的 `install.sh` 以符号链接装好；同样由它维护的还有
`~/.config/kitty/omp_watcher.py` 和 `.common_sh` 里 `# >>> kitty-omp-pool os >>>` 标记块中的 `os` 函数。

## 分项部署

```bash
make nvim        # 只同步一个 ~/.config 目录
make kitty
make dotfiles    # 只同步 .common_sh/.zshrc/.bashrc
make agy         # Antigravity CLI 设置、标题脚本、Stop hook、MCP 配置
make omp         # omp 模型/provider、MCP、主题、扩展
make maki        # maki 配置、自定义 Lua 工具与主题
make bin     # 只装 ~/.local/bin/ai-session
make rime        # 安装/重装 万象拼音（下载上游包 + 放补丁 + 部署）
make rime-update # 升级万象拼音，保留用户词库与自造词
```

`make nvim` 中的目录名可替换为 `bettercmdtab`、`git`、`karabiner`、`kitty`、`neovide`、`sketchybar`。

## 覆盖语义

- `config`、`omp/themes`、`omp/extensions`、`maki/lua`、`maki/themes` 使用 `rsync -a --delete`：目标目录中仓库没有的文件会被删除（`omp/extensions` 排除 herdr 管理的 `herdr-omp-agent-state.ts`）。
- `dotfiles`、`agy/*`、`omp/*.yml`、`omp/mcp.json`、`maki/*` 使用 `install`：只覆盖单个文件，不删除同目录其他内容。
- 排除项：`.git/`、`.DS_Store`、`.venv/`、`.ruff_cache/`、`.rumdl_cache/`、`__pycache__/`、`*.pyc`、`node_modules/`。
- 不会触碰工具自身的状态数据：`~/.omp/agent/*.db`、`~/.omp/logs`、agy 的 `conversations/`、`log/`、`brain/`、`cache/`、`~/.config/maki/pack-lock.json.lock` 与 `skills/`。
- `.common_sh` 里的 `os()` / `hk()` 标记块由 kitty-omp-pool 的 `install.sh` 维护：仓库里存的是最近一次同步的快照，`make dotfiles` 会用这份快照覆盖 `~/.common_sh`，所以跑完 `make dotfiles` 之后请再跑一次 kitty-omp-pool 的 `install.sh` 取最新块。
- `nvim/` 只由本仓库管理。`~/.config/nvim` 里曾经有一份独立 git 仓库（`nvim/` 内也有一份副本），2026-11-28 已删除，两处内容都完整存在于本仓库历史中；不要在 `~/.config/nvim` 里 `git init`。
- 部署前建议退出 agy、omp，避免运行中的进程在部署后回写设置。

## Rime（万象拼音）

`~/Library/Rime` 由 `rime/` 目录以「补丁层」方式管理，不是完整副本：

- 上游是 `amzxyz/rime-wanxiang` 的 Base 安装包（全拼 + 双拼、带声调词库、Lua 扩展），版本与 SHA-256 锁在 `rime/lock.json`（当前 `v18.2.1`）。安装包解压约 68 MB，不入库。
- `make rime` 会把现有 `~/Library/Rime` **整体改名备份**（`~/Library/Rime.bak-<时间戳>`）后重装；`make rime-update` 只替换上游文件并保留 `*.userdb`、`sync/`、`installation.yaml`、`user.yaml`。
- 个人改动只写在 `rime/*.custom.yaml`、`rime/squirrel.yaml`、`rime/wanxiang_phrase_my.dict.yaml` 里，升级后会被重新覆盖进去，不会被冲掉。
- 部署需要鼠鬚管：`brew install --cask squirrel`，脚本用它的 `rime_deployer --build` 重新部署并重启 Squirrel。
- 语法模型 `wanxiang-lts-zh-hans.gram`（约 390 MB，来自 `amzxyz/rime-wanxiang-data` 的 `LTS` 发布）由 `make rime` / `make rime-update` 一并下载；`RIME_SKIP_MODEL=1` 可跳过，之后 `make rime-model` 补。
- 细则（双拼键位怎么换、候选数为什么 ≤ 6、如何回滚）见 [rime/README.md](rime/README.md)。

## 密钥与隐私

仓库不保存密钥。`.common_sh` 只在文件存在时加载：

```bash
~/.secrets_sh
```

```bash
chmod 600 ~/.secrets_sh
```

常用变量：`DEEPSEEK_API_KEY`、`GEMINI_API_KEY`、本地 OpenAI 兼容代理需要的变量等。不要把 `.secrets_sh`、`.env`、真实 token 或带凭据的 URL 加入 Git。

提交前可做一次模式扫描：

```bash
rg -n --hidden -g '!.git' \
  '(sk-[A-Za-z0-9_-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{30,}|-----BEGIN [A-Z ]*PRIVATE KEY-----)' .
```

## 备份与回滚

部署不生成备份。需要保留现场时，先手动复制目标目录，或用 Git 回滚仓库：

```bash
git log --oneline
git checkout <commit> -- <path>
make <target>
```

## 新机器检查清单

- 代理：`.common_sh` 固定 `127.0.0.1:7897`，代理未启动时网络命令会失败。
- 输入法：英文 `com.apple.keylayout.Australian`，中文 Squirrel/Rime。
- 路径：Karabiner shell command 和 Homebrew 均假设 `/opt/homebrew`。
- 模型服务：`omp/models.yml` 指向 `http://127.0.0.1:3425/v1` 的 magpie 本地网关；omp/agy 的模型与 endpoint 是个人服务约定。
- Neovim 外部工具：`git`、`im-select`、LSP、formatter、linter、Tree-sitter CLI，见 [nvim/doc/lsp_lint.md](nvim/doc/lsp_lint.md)。

## 验证

```bash
make -n install                                  # 命令预览
diff -q agy/settings.json ~/.gemini/antigravity-cli/settings.json
diff -q agy/mcp_config.json ~/.gemini/config/mcp_config.json
diff -q omp/config.yml ~/.omp/agent/config.yml
diff -q omp/mcp.json ~/.omp/agent/mcp.json
diff -q maki/init.lua ~/.config/maki/init.lua
diff -q maki/providers.toml ~/.config/maki/providers.toml
diff -q git/ignore ~/.config/git/ignore
diff -q rime/wanxiang.custom.yaml ~/Library/Rime/wanxiang.custom.yaml
diff -q rime/squirrel.yaml ~/Library/Rime/squirrel.yaml
ls ~/Library/Rime/build/wanxiang.prism.bin   # 万象部署成功的标志
nvim --version                                   # 确认 >= 0.12
bash -n sketchybar/sketchybarrc
python3 -c 'compile(open("kitty/tab_bar.py").read(), "kitty/tab_bar.py", "exec")'
```

## 故障排查

| 现象 | 处理 |
|---|---|
| `rsync: command not found` | `brew install rsync` |
| `Permission denied` 写 `~/.omp` | 检查目录属主；设置文件目标权限为 `600` |
| Neovim 启动报 `vim.pack` 不存在 | 升级到 0.12+ |
| 网络命令超时 | 启动 `127.0.0.1:7897` 代理，或临时注释 `.common_sh` 中的 proxy 行 |
| omp 设置被改回 | 退出 omp 后重新 `make omp`；运行中的实例会回写 `config.yml` |
