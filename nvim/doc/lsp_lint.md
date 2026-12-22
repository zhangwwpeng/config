# Lsp

## lsp插件

未使用任何第三方 LSP 插件，使用 Neovim 0.12+ 内置 `vim.lsp.enable()`。

配置文件目录：`lsp/*.lua`
启用入口：`lua/code_lsp.lua`

## 配置

| file_type | lsp | 配置文件 | 职责 | 安装方式 |
| - | - | - | - | - |
| lua | lua_ls | `lsp/lua_ls.lua` | 补全 / 诊断 / 跳转 | `brew install lua-language-server` |
| c / c++ | clangd | `lsp/clangd.lua` | 补全 / 诊断 / 跳转 | `brew install llvm` |
| bash / sh | bashls | `lsp/bashls.lua` | 补全 / 诊断 / 跳转 | `brew install bash-language-server` |
| make | make_ls | `lsp/make_ls.lua` | 补全 / 诊断 / 跳转 / format | `go install github.com/owenrumney/make-ls/cmd/make-ls@latest` |
| python | ruff | `lsp/ruff.lua` | lint 诊断、organize imports | `brew install ruff` |
| python | basedpyright | `lsp/basedpyright.lua` | 类型检查诊断 | `brew install basedpyright` |
| python | pyrefly | `lsp/pyrefly.lua` | 补全 / 跳转 | `brew install pyrefly` |
| systemverilog / verilog | slang-server | `lsp/systemverilog.lua` | 补全 / 诊断 / 跳转 | Manual install（见下）|


### clangd

- 项目根识别：`compile_commands.json`、`.clangd`、`.clang-format` 等
- 建议生成编译数据库：

```bash
cmake -DCMAKE_EXPORT_COMPILE_COMMANDS=ON .
ln -sf build/compile_commands.json .
```

### bashls

- 支持 `bash`、`sh` filetype（`.sh` 通过 `code_treesitter.lua` 注册为 bash 高亮）
- 项目根识别：`.git`；单文件脚本也可 attach
- 诊断依赖 **shellcheck**（可选但推荐）：`brew install shellcheck`

### make_ls

- 支持 `make` filetype（Makefile / makefile / GNUmakefile）
- 项目根识别：`Makefile`、`makefile`、`GNUmakefile`、`.git`
- format 由 LSP 提供（`make-ls` 内置）

### Python 三分工

配置在 `lsp/ruff.lua`、`lsp/basedpyright.lua`、`lsp/pyrefly.lua`，共享 `lua/python_lsp.lua` 的 `root_dir`：

- **ruff**：快速 lint；关闭 format/hover（format 交给 conform）
- **basedpyright**：精确类型诊断；关闭补全/跳转/format 等（交给 pyrefly / ruff / conform）
- **pyrefly**：快速补全和导航；关闭 semantic tokens / code action / hover 等（高亮用 treesitter，其余交给 basedpyright / ruff）

在 `lua/code_lsp.lua` 中启用：

```lua
vim.lsp.enable({
    "lua_ls",
    "clangd",
    "bashls",
    "make_ls",
    "ruff",
    "basedpyright",
    "pyrefly",
})
```

### 诊断显示策略

诊断显示统一在 `lua/ui.lua` 的 `M.setup()` 里配置（`code_lsp.lua` 不再调用 `vim.diagnostic.config`，避免浅合并互相覆盖）：

- `virtual_text`：只在当前行显示，格式 `(message)`；`gK` 切换“只当前行 / 所有行”
- `]d` / `[d` 跳转后自动弹出诊断浮窗（`jump.on_jump`）
- 不画 underline，Insert 模式不更新
- `<leader>d` / `<leader>D`：所有 buffer / 当前 buffer 的诊断汇总到 quickfix
- 所有 server 的 semantic tokens 都在 `LspAttach` 时关掉，高亮统一交给 treesitter；inlay hint 全局开启

### slang_server

安装方式

``` shell
# Clone the repository
git clone https://github.com/hudson-trading/slang-server.git
cd slang-server

# Pull dependencies (slang and reflect-cpp)
git submodule update --init --recursive

# Build with cmake using a C++20 compliant compiler
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j --target slang_server
```

# Lint

## lint插件

    "https://github.com/mfussenegger/nvim-lint",

配置入口：`lua/code_lint.lua`

## 配置

保存时触发 lint（`BufWritePost`）。

| file_type | ext_lint | function | 安装方式 |
| - | - | - | - |
| all_file | typos | 拼写检查 | `brew install typos-cli` |
| c/cpp | clangtidy | lint | `brew install llvm` |
| json / jsonc | jsonlint | 语法检查 | `brew install jsonlint` |
| yaml | yamllint | lint | `brew install yamllint` |
| toml | taplo | 语法检查 | `brew install taplo` |
| systemverilog | svlint | lint | brew install svlint |
| systemverilog | verilator | lint | brew install verilator |
| systemverilog | verible | lint | github下bin文件 |

Python 的 lint 由 **ruff LSP** 负责，不再通过 nvim-lint 重复跑 ruff。

# Format

## format插件

    "https://github.com/stevearc/conform.nvim",

配置入口：`lua/code_format.lua`

| file_type | formatter | 说明 | 安装方式 |
| - | - | - | - |
| lua | stylua | 外部 formatter | `brew install stylua` |
| python | ruff_format | `ruff format` | `brew install ruff` |
| c / c++ | clangd (LSP) | `lsp_format = "fallback"`，走 clangd 内置 format | `brew install llvm` |
| verilog | verible | `verible-verilog-format` | github下bin文件 |
| systemverilog | verible | `verible-verilog-format` | github下bin文件 |
| make | make-ls (LSP) | `lsp_format = "fallback"` | `go install github.com/owenrumney/make-ls/cmd/make-ls@latest` |
| bash / sh | shfmt | 外部 formatter | `brew install shfmt` |
| json / jsonc | jq | 按 `shiftwidth` 缩进 | 系统自带 / `brew install jq` |
| yaml | yamlfmt | 外部 formatter | `brew install yamlfmt` |
| toml | taplo | `taplo format` | `brew install taplo` |
| 其他 | trim_whitespace | 默认 fallback | 内置 |

格式化快捷键：`<C-l>`（同时关闭所有 float window）。

# Treesitter

配置入口：`lua/code_treesitter.lua`
安装脚本：`scripts/treesitter_install.sh`
Parser 安装路径：`~/.local/share/nvim/site/parser/`
Queries 目录：`queries/<lang>/`

## 自动启用 filetype

`c`、`verilog`、`python`、`sh`、`markdown`、`json`、`yaml`、`toml`、`make`、`tcl`

## 已安装 parser

| parser | 来源 |
| - | - |
| python | `tree-sitter/tree-sitter-python` (v0.25.0) |
| bash | `tree-sitter/tree-sitter-bash` |
| json | `tree-sitter/tree-sitter-json` |
| yaml | `tree-sitter-grammars/tree-sitter-yaml` |
| toml | `tree-sitter-grammars/tree-sitter-toml` |
| make | `tree-sitter-grammars/tree-sitter-make` |
| tcl | `tree-sitter-grammars/tree-sitter-tcl` |
| systemverilog | `zhangwwpeng/tree-sitter-systemverilog`（Makefile O3 + 状态表压缩） |

安装：

```bash
bash ~/.config/nvim/scripts/treesitter_install.sh
```
