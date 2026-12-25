------------------------------------------------------------------------
-- render-markdown.nvim：Markdown 渲染（标题 / 列表 / 表格 / 代码块 / 引用 / 链接）
------------------------------------------------------------------------
-- Neovide 已配置 Hack Nerd Font Mono fallback，链接 / callout / 进行中 checkbox
-- 均使用 HackNerdFontMono-Regular.ttf 实测存在码位的 Nerd Font 图标。
local M = {}

-- 内置 callout 表显式配置：按 HackNerdFontMono-Regular.ttf 实测优先选用 Font Awesome 经典图标
-- （tip/hint 用 md-lightbulb_on U+F06E8 替代过高的 fa-lightbulb_o），重心均约 cy=709，
-- 保留全部 27 个 callout 的 raw / highlight / category 不变。
local callouts = {
    -- GitHub
    note = { raw = "[!NOTE]", rendered = " Note", highlight = "RenderMarkdownInfo", category = "github" },
    tip = { raw = "[!TIP]", rendered = "󰛨 Tip", highlight = "RenderMarkdownSuccess", category = "github" },
    important = { raw = "[!IMPORTANT]", rendered = " Important", highlight = "RenderMarkdownHint", category = "github" },
    warning = { raw = "[!WARNING]", rendered = " Warning", highlight = "RenderMarkdownWarn", category = "github" },
    caution = { raw = "[!CAUTION]", rendered = " Caution", highlight = "RenderMarkdownError", category = "github" },
    -- Obsidian
    abstract = { raw = "[!ABSTRACT]", rendered = " Abstract", highlight = "RenderMarkdownInfo", category = "obsidian" },
    summary = { raw = "[!SUMMARY]", rendered = " Summary", highlight = "RenderMarkdownInfo", category = "obsidian" },
    tldr = { raw = "[!TLDR]", rendered = " Tldr", highlight = "RenderMarkdownInfo", category = "obsidian" },
    info = { raw = "[!INFO]", rendered = " Info", highlight = "RenderMarkdownInfo", category = "obsidian" },
    todo = { raw = "[!TODO]", rendered = " Todo", highlight = "RenderMarkdownInfo", category = "obsidian" },
    hint = { raw = "[!HINT]", rendered = "󰛨 Hint", highlight = "RenderMarkdownSuccess", category = "obsidian" },
    success = { raw = "[!SUCCESS]", rendered = " Success", highlight = "RenderMarkdownSuccess", category = "obsidian" },
    check = { raw = "[!CHECK]", rendered = " Check", highlight = "RenderMarkdownSuccess", category = "obsidian" },
    done = { raw = "[!DONE]", rendered = " Done", highlight = "RenderMarkdownSuccess", category = "obsidian" },
    question = { raw = "[!QUESTION]", rendered = " Question", highlight = "RenderMarkdownWarn", category = "obsidian" },
    help = { raw = "[!HELP]", rendered = " Help", highlight = "RenderMarkdownWarn", category = "obsidian" },
    faq = { raw = "[!FAQ]", rendered = " Faq", highlight = "RenderMarkdownWarn", category = "obsidian" },
    attention = { raw = "[!ATTENTION]", rendered = " Attention", highlight = "RenderMarkdownWarn", category = "obsidian" },
    failure = { raw = "[!FAILURE]", rendered = " Failure", highlight = "RenderMarkdownError", category = "obsidian" },
    fail = { raw = "[!FAIL]", rendered = " Fail", highlight = "RenderMarkdownError", category = "obsidian" },
    missing = { raw = "[!MISSING]", rendered = " Missing", highlight = "RenderMarkdownError", category = "obsidian" },
    danger = { raw = "[!DANGER]", rendered = " Danger", highlight = "RenderMarkdownError", category = "obsidian" },
    error = { raw = "[!ERROR]", rendered = " Error", highlight = "RenderMarkdownError", category = "obsidian" },
    bug = { raw = "[!BUG]", rendered = " Bug", highlight = "RenderMarkdownError", category = "obsidian" },
    example = { raw = "[!EXAMPLE]", rendered = " Example", highlight = "RenderMarkdownHint", category = "obsidian" },
    quote = { raw = "[!QUOTE]", rendered = " Quote", highlight = "RenderMarkdownQuote", category = "obsidian" },
    cite = { raw = "[!CITE]", rendered = " Cite", highlight = "RenderMarkdownQuote", category = "obsidian" },
}

-- bamboo_bamboo 没定义 DiffText/DiffAdd/DiffChange/DiffDelete、@markup.heading.N.markdown，
-- 插件默认链接过去就是青/亮绿等刺眼底色 + 全灰前景；这里按 bamboo 调色板显式写死，
-- 不用 default = true（要覆盖插件自己的 link 定义）。ColorScheme 后重设一次。
local highlights = {
    -- 标题改用提亮加饱和的 bamboo 暖色/绿色系，无蓝紫；显式 italic = false 避免 @spell 残留斜体。
    RenderMarkdownH1 = { fg = "#ff9d66", bold = true, italic = false },
    RenderMarkdownH2 = { fg = "#f5cd7a", bold = true, italic = false },
    RenderMarkdownH3 = { fg = "#9fdc78", bold = true, italic = false },
    RenderMarkdownH4 = { fg = "#6fe3c0", bold = true, italic = false },
    RenderMarkdownH5 = { fg = "#f39bb9", bold = true, italic = false },
    RenderMarkdownH6 = { fg = "#dcc89e", bold = true, italic = false },
    RenderMarkdownH1Bg = { bg = "#3d2b20" },
    RenderMarkdownH2Bg = { bg = "#3c3322" },
    RenderMarkdownH3Bg = { bg = "#283c29" },
    RenderMarkdownH4Bg = { bg = "#203c35" },
    RenderMarkdownH5Bg = { bg = "#3c2631" },
    RenderMarkdownH6Bg = { bg = "#333028" },
    RenderMarkdownBullet = { fg = "#f0945d" },
    RenderMarkdownQuote = { fg = "#928374", italic = true },
    RenderMarkdownQuote1 = { fg = "#8fb573" },
    RenderMarkdownQuote2 = { fg = "#83c092" },
    RenderMarkdownQuote3 = { fg = "#83a598" },
    RenderMarkdownQuote4 = { fg = "#9d7cd8" },
    RenderMarkdownQuote5 = { fg = "#e49cb1" },
    RenderMarkdownQuote6 = { fg = "#f0945d" },
    RenderMarkdownTableHead = { fg = "#e2c792", bold = true },
    RenderMarkdownTableRow = { fg = "#aaaaaa", bg = "#232922" },
    RenderMarkdownLink = { fg = "#83c092", underline = true },
    RenderMarkdownLinkTitle = { fg = "#928374", underline = true },
    RenderMarkdownWikiLink = { fg = "#9d7cd8", underline = true },
    RenderMarkdownCode = { bg = "#1b211a" },
    RenderMarkdownCodeInline = { fg = "#68baae", bg = "NONE", italic = false },
    RenderMarkdownCodeInfo = { fg = "#bdaa86", italic = false },
    -- 插件用 bg_as_fg 把此组的 bg 当边框字形 fg：边框线实际是 #1b211a（与代码块背景同色，
    -- 近似隐形）；language 标签（含图标）会被叠加此组，用暖金常规字重（不加粗）。
    RenderMarkdownCodeBorder = { fg = "#e5b567", bg = "#1b211a", bold = false },
    RenderMarkdownCodeFallback = { fg = "#8ec07c", bold = false, italic = false },
    RenderMarkdownInfo = { fg = "#83a598" },
    RenderMarkdownSuccess = { fg = "#8fb573" },
    RenderMarkdownWarn = { fg = "#e2c792" },
    RenderMarkdownError = { fg = "#e75a7c" },
    RenderMarkdownHint = { fg = "#9d7cd8" },
    RenderMarkdownUnchecked = { fg = "#928374" },
    RenderMarkdownChecked = { fg = "#8fb573" },
    RenderMarkdownTodo = { fg = "#ceba49" },
    RenderMarkdownDash = { fg = "#565656" },
    RenderMarkdownSign = { fg = "#928374", bg = "#232922" },
    -- mini.icons 按 bamboo 调色板显式上色，避免 fallback 到全灰 Diagnostic* 组。
    MiniIconsAzure = { fg = "#68baae" },
    MiniIconsBlue = { fg = "#82aaff" },
    MiniIconsCyan = { fg = "#4fd6be" },
    MiniIconsGreen = { fg = "#a8d672" },
    MiniIconsGrey = { fg = "#bdaa86" },
    MiniIconsOrange = { fg = "#f0945d" },
    MiniIconsPurple = { fg = "#c099ff" },
    MiniIconsRed = { fg = "#e75a7c" },
    MiniIconsYellow = { fg = "#e5b567" },
}

local function apply_highlights()
    for name, spec in pairs(highlights) do
        vim.api.nvim_set_hl(0, name, spec)
    end
    -- 标题正文的 treesitter 高亮（@markup.heading.N.markdown）默认链到 @markup.heading.N，
    -- bamboo 下是灰 #928374，这里逐级 link 到我们的 RenderMarkdownHN，让文字/图标同色。
    -- 只改带级别的组，@markup.heading（无级别）不动。
    for level = 1, 6 do
        local hl = "RenderMarkdownH" .. level
        local fg_spec = highlights[hl]
        local bg_spec = highlights[hl .. "Bg"]
        vim.api.nvim_set_hl(0, "@markup.heading." .. level .. ".markdown", { link = hl })
        vim.api.nvim_set_hl(0, "@markup.heading." .. level, { link = hl })
        -- 标题三行整行同色块（含 sign 列、行号列及下色块合并的 ─ 横线）；HnNum 同底色兜底隐去行号
        vim.api.nvim_set_hl(0, hl .. "Sign", { fg = fg_spec.fg, bg = bg_spec.bg })
        vim.api.nvim_set_hl(0, hl .. "Num", { fg = bg_spec.bg, bg = bg_spec.bg })
        vim.api.nvim_set_hl(0, hl .. "Div", { fg = "#565656", bg = bg_spec.bg })
    end
    -- render-markdown 的 core/colors.lua 会在首次渲染时缓存 bg_as_fg / combine；
    -- ColorScheme 或热重载覆写 RenderMarkdownHnBg 后必须强制刷新缓存，否则上下色块仍用旧色。
    local ok_colors, rm_colors = pcall(require, "render-markdown.core.colors")
    if ok_colors then
        if rm_colors.reload then
            rm_colors.reload()
        end
        for level = 1, 6 do
            local fg_hl = "RenderMarkdownH" .. level
            rm_colors.bg_as_fg(fg_hl .. "Bg", true)
            rm_colors.combine(fg_hl, "RenderMarkdownSign", true)
        end
        rm_colors.bg_as_fg("RenderMarkdownCodeBorder", true)
    end
end

-- 仅在 Markdown 窗口把 Normal/NormalNC 映射到 RenderMarkdownBody（#bdaa86），
-- 保留其它 winhighlight 映射；同一窗口切回非 Markdown 时移除这两项，避免污染代码窗口。
local function set_md_winhl(win, enabled)
    local cur = vim.wo[win].winhighlight
    local parts = {}
    if cur and cur ~= "" then
        for entry in vim.gsplit(cur, ",", { plain = true, trimempty = true }) do
            if entry ~= "Normal:RenderMarkdownBody" and entry ~= "NormalNC:RenderMarkdownBody" then
                parts[#parts + 1] = entry
            end
        end
    end
    if enabled then
        parts[#parts + 1] = "Normal:RenderMarkdownBody"
        parts[#parts + 1] = "NormalNC:RenderMarkdownBody"
    end
    vim.wo[win].winhighlight = table.concat(parts, ",")
end

-- Markdown 窗口：按窗口右缘换行；linebreak 让英文按词/标点断行（避免 "ena|bled" 这种
-- 单词中间被劈开），中文仍可逐字填满，右缘基本保持齐整；breakindentopt=list:3 只对匹配
-- formatlistpat 的列表行（无序/有序/checkbox）给 3 列悬挂缩进，对齐「●  」「☐  」「1. 」
-- 各自正文列（2 位有序「10. 」正文宽 4 列，续行落在同列 3）；
-- 普通段落、代码块、引用、标题、表格折行不会被莫名缩进。
-- 只设窗口/buffer 局部选项；全局 wrap/linebreak 不动。插件缺失时也要生效，所以注册放在 setup 之外。
local MD_STATUSCOLUMN = "%!v:lua.require'markdown_heading_divider'.statuscolumn()"

local function apply_md_winopts(win, buf)
    vim.wo[win].wrap = true
    vim.wo[win].linebreak = true
    vim.wo[win].breakindent = true
    vim.wo[win].breakindentopt = "list:3"
    if vim.wo[win].statuscolumn == "" then
        vim.wo[win].statuscolumn = MD_STATUSCOLUMN
    end
    vim.bo[buf].formatlistpat = [[^\s*\d\+[.)]\s\+\|^\s*[-*+]\s\+]]
    set_md_winhl(win, true)
end

local function on_md_buffer(args)
    local is_md = vim.bo[args.buf].filetype == "markdown"
    for _, win in ipairs(vim.fn.win_findbuf(args.buf)) do
        if is_md then
            apply_md_winopts(win, args.buf)
        else
            set_md_winhl(win, false)
            if vim.wo[win].breakindentopt == "list:3" then
                vim.wo[win].breakindentopt = ""
            end
            if vim.wo[win].statuscolumn == MD_STATUSCOLUMN then
                vim.wo[win].statuscolumn = ""
            end
        end
    end
end

local function register_md_winopts()
    local group = vim.api.nvim_create_augroup("RenderMarkdownWrap", { clear = true })
    vim.api.nvim_create_autocmd("FileType", {
        group = group,
        pattern = "markdown",
        callback = on_md_buffer,
    })
    vim.api.nvim_create_autocmd("BufWinEnter", {
        group = group,
        callback = on_md_buffer,
    })
    -- 模块加载时已打开的 markdown 窗口（如 nvim file.md 启动后才走到这里）也补上
    for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[buf].filetype == "markdown" then
            apply_md_winopts(win, buf)
        end
    end
end

register_md_winopts()

local function refresh_attached_buffers()
    local ok_mgr, manager = pcall(require, "render-markdown.core.manager")
    local ok_api, api = pcall(require, "render-markdown.api")
    if not (ok_mgr and ok_api) then
        return
    end
    local divider = require("markdown_heading_divider")
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(buf) and manager.attached(buf) then
            if api.get(buf) == true then
                api.render({ buf = buf, force = true })
            else
                divider.clear(buf)
            end
        end
    end
end

function M.setup(opts)
    local force = opts and opts.force or false
    if M._setup_done and not force then
        return
    end
    -- 插件由 init.lua 的 vim.pack.add 安装；还没装好（或离线）时不报错
    if not pcall(require, "render-markdown") then
        return
    end
    M._setup_done = true
    -- 防竞态：确保 mini.icons 在首次解析图标 provider 前已完成 setup
    if not _G.MiniIcons then
        pcall(function()
            require("mini.icons").setup()
        end)
    end
    local ok_icons, rm_icons = pcall(require, "render-markdown.lib.icons")
    if ok_icons and rm_icons.provider and rm_icons.provider.name == nil then
        rm_icons.provider = nil
    end
    local ok_state, rm_state = pcall(require, "render-markdown.state")
    local saved_global_enabled = nil
    local saved_buf_enabled = {}
    if ok_state and rm_state.config ~= nil then
        saved_global_enabled = rm_state.enabled
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
            local cfg = rm_state.get_config(buf)
            if cfg ~= nil then
                saved_buf_enabled[buf] = cfg.enabled
            end
        end
    end
    local divider = require("markdown_heading_divider")
    pcall(vim.treesitter.language.register, "markdown", "pi-chatbox")
    require("render-markdown").setup({
        file_types = { "markdown", "pi-chatbox", "codecompanion" },
        -- 除默认 n/c/t 外：
        -- v/V：选中文本时表格/标题等不退回原始 Markdown，避免布局跳动；
        -- i：chatbox 输入时焦点在 compose buffer，会话 buffer 不在当前窗口，
        --    render-markdown 会按全局 insert 模式判定而不渲染，必须显式包含 i。
        render_modes = { "n", "c", "t", "v", "V", "i" },
        -- anti_conceal 关闭：光标所在行不再整段退回原始 Markdown
        anti_conceal = { enabled = false },
        -- 渲染态 conceallevel=3，且 concealcursor=nc：Normal 浏览时光标行也不露出 ** / []()
        win_options = {
            conceallevel = { default = vim.o.conceallevel, rendered = 3 },
            concealcursor = { default = "", rendered = "nc" },
        },
        heading = {
            -- 去掉标题前图标/数字，仅用空格 overlay 盖住原始 # 并保留 H1–H6 逐级缩进
            icons = { " ", " ", " ", " ", " ", " " },
            position = "overlay",
            width = "full", -- 全宽底色
            sign = false, -- 标题三行整行色块（含 sign/行号列及合并 ─ 的下色块）统一由 markdown_heading_divider 绘制
            border = false,
            left_pad = 0,
            right_pad = 1,
        },
        bullet = {
            icons = { "●", "○", "◆", "◇" },
            -- render-markdown 对无序与有序列表共用 right_pad；仅对无序 marker (-/*/+ ) 补 1 空格，
            -- 渲染为「●  文字」，与有序「1. 文字」正文起始列对齐；有序保持 0 避免多出一列。
            right_pad = function(ctx)
                local marker = vim.trim(ctx.value)
                return (marker == "-" or marker == "*" or marker == "+") and 1 or 0
            end,
        },
        checkbox = {
            unchecked = { icon = "☐ " },
            checked = { icon = "☑ " },
            -- 图标自带 1 空格，再补 1 空格渲染为「☐  文字」/「☑  文字」/「◐  文字」，与无序/有序对齐
            right_pad = 1,
            custom = {
                todo = { raw = "[-]", rendered = "󰥔 ", highlight = "RenderMarkdownTodo", scope_highlight = nil },
            },
        },
        code = {
            sign = false,
            position = "right", -- 语言标签放卡片右上角
            language_icon = true, -- 由 mini.icons 提供图标，Neovide 已配 Hack Nerd Font Mono fallback
            language_name = true,
            language_info = true, -- ```python {filename="demo.py"} 的 info 段
            language_pad = 2, -- 右上角语言标签右侧留白
            width = "block", -- 块状深色卡片，不铺满整行
            border = "thick", -- 上下保留与正文同色的留白行
            left_pad = 2,
            right_pad = 4,
            min_width = 45,
            inline_pad = 0, -- 避免无序 bullet 后紧跟行内代码时叠加出多余左空格
        },
        pipe_table = {
            enabled = true,
            preset = "round", -- 圆角边框，配合 Neovide box-drawing native
            cell = "padded",
            wrap = true,
            grid = true, -- 每行之间画横线，长单元格换行后仍成网格
        },
        callout = callouts,
        latex = { enabled = false }, -- 本机没有 utftex / latex2text，别去转换
        overrides = {
            filetype = {
                ["pi-chatbox"] = {
                    heading = {
                        sign = false,
                        icons = { " ", " ", " ", " ", " ", " " },
                        position = "overlay",
                        width = "block",
                        border = false,
                        left_pad = 0,
                        right_pad = 1,
                    },
                    code = {
                        sign = false,
                        width = "block",
                        border = "hide",
                        position = "right",
                        language_icon = true,
                        language_name = true,
                        language_pad = 1,
                        left_pad = 1,
                        right_pad = 2,
                        min_width = 20,
                    },
                    sign = { enabled = false },
                    pipe_table = {
                        enabled = true,
                        preset = "round",
                        cell = "padded",
                        wrap = true,
                        grid = true,
                    },
                },
            },
        },
        on = {
            render = function(ctx)
                require("markdown_heading_divider").render(ctx.buf, ctx.win)
            end,
            clear = function(ctx)
                require("markdown_heading_divider").clear(ctx.buf)
            end,
        },
    })
    if ok_state and saved_global_enabled ~= nil then
        rm_state.enabled = saved_global_enabled
        for buf, enabled in pairs(saved_buf_enabled) do
            if vim.api.nvim_buf_is_valid(buf) then
                rm_state.get(buf).enabled = enabled
            end
        end
    end
    apply_highlights()
    local ok_mgr, rm_mgr = pcall(require, "render-markdown.core.manager")
    if ok_mgr then
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
            if vim.api.nvim_buf_is_loaded(buf) and (vim.bo[buf].filetype == "pi-chatbox" or vim.bo[buf].filetype == "codecompanion") then
                pcall(rm_mgr.attach, buf)
            end
        end
    end
    vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("RenderMarkdownCfg", { clear = true }),
        callback = apply_highlights,
    })
    -- 三行色块、同列 ▋ 竖线与底部全宽 ─（由 on.render / on.clear 回调驱动）
    divider.setup({ force = force })
    -- 覆盖 vim.pack.add 加载时默认配置排队的初始渲染，并确保热重载后立即重绘（跳过已禁用 buffer）
    vim.schedule(refresh_attached_buffers)
end

function M.reload()
    if not pcall(require, "render-markdown") then
        apply_highlights()
        return
    end
    if M._setup_done then
        apply_highlights()
        require("markdown_heading_divider").setup({ force = true })
        refresh_attached_buffers()
        return
    end
    M.setup({ force = true })
end

return M
