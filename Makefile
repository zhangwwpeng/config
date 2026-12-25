# 用本仓库覆盖 ~/.config 与 ~/ 下的 dotfiles（以仓库为准，目标端多余文件会被删除）。
CONFIG_DIRS := bettercmdtab git karabiner kitty neovide nvim sketchybar
DOTFILES    := .common_sh .zshrc .bashrc
AGY_FILES    := settings.json
OMP_FILES    := config.yml models.yml
MAKI_FILES_644 := AGENTS.md init.lua mcp.toml plugin.toml providers.toml
MAKI_FILES_600 := pack-lock.json permissions.toml
BIN_DIR := $(HOME)/.local/bin

RSYNC := rsync -a --delete \
	--exclude .git/ --exclude .DS_Store \
	--exclude .venv/ --exclude .ruff_cache/ --exclude .rumdl_cache/ \
	--exclude __pycache__/ --exclude '*.pyc' --exclude node_modules/

.PHONY: install config dotfiles agy omp maki bin rime rime-update rime-deploy rime-model rime-check launchers $(CONFIG_DIRS)

install: config dotfiles agy omp maki bin

config: $(CONFIG_DIRS)

$(CONFIG_DIRS):
	@mkdir -p $(HOME)/.config/$@
	$(RSYNC) $@/ $(HOME)/.config/$@/

dotfiles:
	@for f in $(DOTFILES); do install -m 0644 $$f $(HOME)/$$f && echo "$$f -> $(HOME)/$$f"; done

# Antigravity CLI 设置、标题脚本、Stop 通知 hook 与 MCP 配置
agy:
	@mkdir -p $(HOME)/.gemini/antigravity-cli $(HOME)/.gemini/config
	@for f in $(AGY_FILES); do install -m 0600 agy/$$f $(HOME)/.gemini/antigravity-cli/$$f && echo "agy/$$f -> $(HOME)/.gemini/antigravity-cli/$$f"; done
	install -m 0755 agy/title.sh $(HOME)/.gemini/antigravity-cli/title.sh
	install -m 0644 agy/hooks.json $(HOME)/.gemini/config/hooks.json
	install -m 0644 agy/mcp_config.json $(HOME)/.gemini/config/mcp_config.json

# omp 模型/provider、MCP、主题与扩展
omp:
	@mkdir -p $(HOME)/.omp/agent/themes $(HOME)/.omp/agent/extensions
	@for f in $(OMP_FILES); do install -m 0600 omp/$$f $(HOME)/.omp/agent/$$f && echo "omp/$$f -> $(HOME)/.omp/agent/$$f"; done
	install -m 0644 omp/mcp.json $(HOME)/.omp/agent/mcp.json
	$(RSYNC) omp/themes/ $(HOME)/.omp/agent/themes/
	$(RSYNC) --exclude herdr-omp-agent-state.ts omp/extensions/ $(HOME)/.omp/agent/extensions/

# maki 配置、自定义 Lua 工具与主题
maki:
	@mkdir -p $(HOME)/.config/maki/lua $(HOME)/.config/maki/themes
	@for f in $(MAKI_FILES_644); do install -m 0644 maki/$$f $(HOME)/.config/maki/$$f && echo "maki/$$f -> $(HOME)/.config/maki/$$f"; done
	@for f in $(MAKI_FILES_600); do install -m 0600 maki/$$f $(HOME)/.config/maki/$$f && echo "maki/$$f -> $(HOME)/.config/maki/$$f"; done
	$(RSYNC) maki/lua/ $(HOME)/.config/maki/lua/
	$(RSYNC) maki/themes/ $(HOME)/.config/maki/themes/

# ~/.local/bin 下的个人脚本
bin:
	@mkdir -p $(BIN_DIR)
	install -m 0755 bin/ai-session $(BIN_DIR)/ai-session && echo "bin/ai-session -> $(BIN_DIR)/ai-session"

# Rime（万象拼音）：rime/ 是补丁层，上游安装包按 rime/lock.json 下载。需要联网，不放进 install。
# 详见 rime/README.md
rime:
	./scripts/rime-install.sh

rime-update:
	./scripts/rime-update.sh

# 只把 rime/ 的补丁推进 ~/Library/Rime 并重新部署（改外观/键位后用它，秒级）
rime-deploy:
	./scripts/rime-deploy.sh

# 体检：版本、补丁一致性、外观文件、语法模型、部署产物、最近报错（只读）
rime-check:
	./scripts/rime-check.sh

# 只补语法模型（约 390 MB），不动词库与用户数据
rime-model:
	./scripts/rime-model.sh

# 生成 ~/Applications/New Kitty.app、New Neovide.app：Spotlight 里直接新开实例而不是调旧窗口
launchers:
	./scripts/macos-launchers.sh
