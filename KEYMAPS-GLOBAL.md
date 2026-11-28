# 全局键位（macOS / Karabiner / BetterCmdTab / Kitty）

只覆盖**输入法以上、Neovim 以下**的两层：系统全局层与 Kitty 终端层。Neovim、Neovide、Shell、Rime 不在此文（见 [KEYMAPS.md](KEYMAPS.md)）。

数据来源，可逐条核对：

- `karabiner/karabiner.json`（profile「Default」是唯一选中项）
- `kitty/kitty.conf`（`kitty_mod`、显式 `map` 行；注释掉的 `# map` 行代表"上游默认值"）
- `bettercmdtab/config.json`
- `defaults read com.apple.symbolichotkeys`

---

## 0. 链路与约定

```mermaid
flowchart LR
  P["物理按键"] --> K["Karabiner-Elements"]
  K --> S["macOS / 输入法"]
  K --> A["应用（Kitty 等）"]
```

| 约定 | 值 | 来源 |
|---|---|---|
| `Caps Lock` | → `Left Shift + Left Option` | Karabiner `caps_lock → left_shift+left_option` |
| Kitty 的 `kitty_mod` | `alt + shift` | `kitty.conf:2509` |
| 因此 `Caps + 键` ≡ `kitty_mod + 键` | 两者等价，下文统一写 `Caps + 键` | 组合推断 |

---

## 1. Karabiner-Elements（全局拦截）

### 1.1 简单映射（3 条）

| 物理键 | 映射为 | 说明 |
|---|---|---|
| `international3` | `` ` `` | 日式键盘反引号位 |
| `japanese_eisuu` | `Space` | 日式键盘左空格位 |
| `japanese_kana` | `Space` | 日式键盘右空格位 |

### 1.2 复杂规则（8 条，其中 Yabai 一条未启用；生效 9 个 manipulator）

| 触发键 | 动作 | 所属规则 |
|---|---|---|
| `Caps + [` | shell：切英文输入法 → `kitten quick-access-terminal` | Open quick-access-terminal with Caps+[ |
| `Left Option`（单独按） | 透传 `Left Option` | option setting |
| `Caps + Tab` | `Cmd + Tab`（交给 macOS 原生切换器：一下就到上一个窗口） | Caps+Tab switch to last app |
| `Ctrl + M` | `Cmd + Tab`（同上：一键切回上次的窗口/应用） | 同上（同一规则里的第二个 manipulator） |
| `Caps + p` | `Ctrl + Shift + Tab`（上一个标签；Kitty/浏览器通用） | Caps+p/n switch tabs |
| `Caps + n` | `Ctrl + Tab`（下一个标签） | 同上 |
| `Caps + h` / `Caps + l` | `Ctrl + ←` / `Ctrl + →`（切换桌面/Space） | Caps+h/l switch desktop |
| `Caps Lock` | `Left Shift + Left Option` | Caps Lock -> Shift+Option |
| `Ctrl + k` | `Return` | Map ctrl + k to enter |
| `Ctrl + h` | `BackSpace` | Map ctrl + h to backspace |
| `Ctrl + [` | `Escape` | Map ctrl + [ to escape |

> **未启用**：`Yabai map hypr+num to switch workspace`（`Caps + 1..9` → `yabai -m space --focus N`）在 `karabiner.json` 里是 `"enabled": false`，按了没反应。

### 1.3 Karabiner 会遮蔽的下层按键

| 被吃掉的组合 | 下层原本用途 |
|---|---|
| `Caps + [ m p n h l` | Kitty 的 `kitty_mod+[`、`m`、`p`、`n`、`h`、`l`（在 Kitty 里改也没用，按不出来；`p`/`n` 变切标签、`h`/`l` 变切桌面） |
| `Ctrl + h` / `Ctrl + k` / `Ctrl + [` | 任何应用内的同组合（Neovim 的 `<C-h>`、`<C-k>`、`<C-[>` 都被改写） |

---

## 2. macOS 系统快捷键（实际启用项）

| 快捷键 | 动作 | 热键编号 |
|---|---|---|
| `Ctrl + Space` | 选择上一个输入法 | 60（启用） |
| `Ctrl + Option + Space` | 选择下一个输入法 | 61（启用） |
| `Cmd + Space` | Spotlight 搜索 | 64（启用） |
| `Cmd + Option + Space` | Finder 搜索窗口 | 65（启用） |
| `Ctrl + ←` / `Ctrl + →` | 上一个 / 下一个桌面（Space） | 79 / 81（**本次手动启用**，原来关闭） |

其余系统快捷键保持 macOS 默认。

> **全屏 vs 铺满**：
> - Kitty 里已改为「铺满当前桌面」（`macos_traditional_fullscreen yes`）：`Caps + F11` 或 `Ctrl + Cmd + F`，**不新建 Space**。
> - 其它应用 `Ctrl + Cmd + F` 仍是 macOS 原生全屏（**会新建 Space**）；想只铺满要用菜单「缩放 / Zoom」，它没有默认快捷键，可在 系统设置 → 键盘 → 键盘快捷键 → App 快捷键 里给「所有应用程序」加一个。

---

## 3. BetterCmdTab（应用切换器）

| 项 | 值 | 来源 |
|---|---|---|
| 主切换键（面板） | **`Caps + m`**（= `Shift+Option+M`，BetterCmdTab 自己注册，不经 Karabiner）：点一下即保持打开，选完 `Enter` 确认 | 应用偏好 `BetterShortcuts_switchApps` + `stayOpenOnQuickTap/Release` |
| 直达上次窗口 | **`Caps + Tab`** → `Cmd + Tab`（macOS 原生切换器，单次即切回上一个窗口） | `karabiner.json` 规则 `Caps+Tab switch to last app` |
| 直接激活槽位 | 第 1–3 位：Chrome、Neovide、Kitty，其余空 | `directActivationBindings` |
| 作用域快捷切换 | 1 个：`allAppsCurrentSpace`（当前 Space 内全部应用） | `scopedShortcutList` |
| 菜单栏图标 | 隐藏 | `hideMenuBarIcon: true` |

具体按键在 BetterCmdTab 设置界面维护，`config.json` 只存语义 ID。

---

## 4. Kitty 终端层

`kitty_mod = alt + shift`（= 物理 `Caps`）。「显式」= 本仓库 `kitty.conf` 里真实写着的 `map` 行；「默认」= 上游内置（本仓库以注释形式保留，注释不等于关闭）。

### 4.1 显式绑定（19 条）

| 键 | 动作 | 是否覆盖默认 |
|---|---|---|
| `Caps + 1`…`Caps + 9` | `goto_tab N` | 覆盖默认 `kitty_mod+1..9`（默认是 `goto_tab`，等价） |
| `Caps + h` / `Caps + l` | `previous_tab` / `next_tab` | `h` **覆盖**默认 `show_scrollback`；但两者**已被 Karabiner 的切桌面规则遮蔽**，实际按不出来（切标签请用 `Caps+p` / `Caps+n`） |
| `Caps + j` | `kitten hints --type word --program -` | **覆盖**默认 `scroll_line_down` |
| `Caps + k` | `command_palette` | **覆盖**默认 `scroll_line_up` |
| `Caps + f` | `focus_visible_window` | **覆盖**默认 `move_window_forward` |
| `Caps + b` | `next_layout` | **覆盖**默认 `move_window_backward` |
| `Caps + r` | `set_tab_title` | **覆盖**默认 `start_resizing_window` |
| `Caps + u` / `Caps + y` | `load_config_file …tabbar-left.conf` / `…tabbar-bottom.conf` | `u` **覆盖**默认 `unicode_input`；`y` 为新增 |
| `Caps + o` | `launch --type=background kitten quick-access-terminal`：**下拉终端**（quake 式），再按一次隐藏 | **覆盖**默认 `pass_selection_to_program` |
| `Caps + a` | `new_tab` | 新增（`Ctrl+Enter` 已取消绑定，交回应用） |

### 4.2 仍生效的内置默认（未改，常被误以为已关）

| 键 | 动作 |
|---|---|
| `Caps + t` | `new_tab` |
| `Caps + q` | `close_tab` |
| `Caps + w` | `close_window` |
| `Caps + n` | `new_os_window`（被 Karabiner `Caps+n` 遮蔽） |
| `Caps + ;` | `new_window` |
| `Caps + enter` | `new_window_with_cwd` |
| `Caps + [` / `Caps + ]` | `previous_window` / `next_window`（`Caps+[` 被 Karabiner 遮蔽） |
| `Caps + up` / `Caps + down` | 逐行上 / 下滚动 |
| `Caps + page_up` / `Caps + page_down` | 整页上 / 下滚动 |
| `Caps + equal` / `Caps + minus` | 字号 +2 / -2 |
| `Caps + 0` | `tenth_window`（第 10 个窗口，**不是**重置字号） |
| `Caps + z` / `Caps + x` | 跳到上 / 下一个命令提示符 |
| `Caps + g` | 显示上一条命令的输出 |
| `Caps + e` | `open_url_with_hints` |
| `Caps + p>…`（前缀键） | `kitten hints` 系列（路径 / 文件 / 行号 / 哈希 / 链接） |
| `Caps + a>m` / `Caps + a>l` | 背景不透明度 +0.1 / -0.1（**已被 `Caps+a = new_tab` 遮蔽**，按不出来） |
| `Caps + f2` / `Caps + f5` / `Caps + f6` | 编辑配置 / 重载配置 / 调试配置 |
| `Caps + F11` / `Ctrl + Cmd + F` | `toggle_fullscreen`：**铺满当前桌面**（`macos_traditional_fullscreen yes`，不新建 Space；再按还原） |
| `Caps + c` / `Caps + v` / `Caps + s` | 复制 / 粘贴 / 粘贴选区 |
| `Ctrl + Tab` / `Ctrl + Shift + Tab` | 下一个 / 上一个标签 |
| `Shift + Cmd + ]` / `Shift + Cmd + [` | 下一个 / 上一个标签 |
| `Cmd + c` / `Cmd + v` | 系统复制 / 粘贴（Kitty 默认直接放行给 macOS） |

> `kitty.conf` 里这些行是**注释状态**，但注释 ≠ 关闭：kitty 的内置默认照样生效，注释只是"不改写默认"。

### 4.3 本仓库保持注释的（= 用上游默认）

翻页/滚动类（`Caps+up/down`、`Caps+page_up/page_down`、`Cmd+up/down`）、`Caps+c/v/s/o`、`Cmd+c/v` 的显式重绑、`Cmd+t` / `Cmd+w` 等共 127 行，都在 `kitty.conf` 里保持注释。

---

## 5. 冲突速查（改键前先看这张）

| 前缀 | 归属 | 已被占用 |
|---|---|---|
| `Caps + 键` | Karabiner → Kitty `kitty_mod` | `[ m p n h l`（Karabiner 抢走：`p`/`n` 切标签、`h`/`l` 切桌面）；`j k f b r t q w u y ; o`（Kitty 已用） |
| `Ctrl + 键` | Karabiner → 全局 | `h k [`（改写为 BackSpace / Return / Escape） |
| `Ctrl + Space` / `Ctrl + Option + Space` | macOS 输入法 | 上 / 下一个输入法 |
| `Cmd + Space` / `Cmd + Option + Space` | macOS | Spotlight / Finder 搜索 |
| `Cmd + Tab` | BetterCmdTab | 应用切换器 |

**可自由改键的空档**：`Caps + 其余字母`（`a c d g i s v x z` 等）、`Ctrl + 其余字母`、`Opt + 字母`（Karabiner 只拦 `Caps` 组合）。

---

## 6. 各层配置位置与生效方式

| 层 | 文件 | 生效方式 |
|---|---|---|
| Karabiner | `karabiner/karabiner.json` | `make karabiner` → 自动重载 |
| Kitty | `kitty/kitty.conf` | `make kitty`，或 `Caps + f5` 重载配置 |
| BetterCmdTab | `bettercmdtab/config.json` | `make bettercmdtab`，或用其设置界面 |
| 系统快捷键 | 系统设置 → 键盘 → 键盘快捷键 | 即时生效 |
