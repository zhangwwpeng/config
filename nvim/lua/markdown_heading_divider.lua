------------------------------------------------------------------------
-- 标题上下色块、同列竖线 ▋ 与底部细分隔线（render-markdown 的补充）
------------------------------------------------------------------------
-- 由 render-markdown 的 on.render / on.clear 与轻量 WinScrolled 驱动：
--   行 1（above virt_line）：[fold_pad] + "▋ "(HnSign) + 空白铺满(HnBg)
--   行 2（真实标题行）      ：sign "▋ "(HnSign) + statuscolumn 隐去行号(HnBg) + 正文(HnBg)
--   行 3（below virt_line）：[fold_pad] + "▋ "(HnSign) + 全宽 "─"(HnDiv: fg=#565656, bg=HnBg)
-- 性能与多窗口策略：
--   - 仅绘制可见窗口并集区间（w0..w$ + VIEWPORT_PAD 缓冲）内的标题 extmark；
--   - statuscolumn() 热路径使用帧级缓存（单次 vim.schedule 清空），
--     窗口 gutter 每帧最多查询一次；
--   - 多窗口同时显示同一 buffer 且 (fold_w, sign_w) 不一致时，divider 自动清空回退到
--     render-markdown 默认标题渲染（防止 buffer 级 extmark 错位/泄漏），冲突解除后自动恢复。
------------------------------------------------------------------------
local M = {}

local ns = vim.api.nvim_create_namespace("MarkdownHeadingDivider")
local group = vim.api.nvim_create_augroup("MarkdownHeadingDivider", { clear = true })

local VIEWPORT_PAD = 15

local query
local cache = {} ---@type table<integer, { tick: integer, line_count: integer, heads: { start: integer, level: integer }[], head_rows: table<integer, integer> }>
local rendered = {} ---@type table<integer, { tick: integer, fold_w: integer, sign_w: integer, fill_w: integer, ranges: integer[][] }>
local win_views = {} ---@type table<integer, { buf: integer, topline: integer, topfill: integer, lnum: integer }>
local adjusting_topfill = {} ---@type table<integer, boolean>
local setup_done = false

local frame_cache = nil ---@type { wins: table<integer, table> }|nil
local frame_clear_scheduled = false

local SPACES = {}
for i = 0, 16 do
    SPACES[i] = string.rep(" ", i)
end
local function spaces(n)
    if n <= 0 then
        return ""
    end
    return SPACES[n] or string.rep(" ", n)
end

local function clear_frame_cache()
    frame_clear_scheduled = false
    frame_cache = nil
end

local function ensure_frame_cache()
    if frame_cache then
        return frame_cache
    end
    frame_cache = { wins = {} }
    if not frame_clear_scheduled then
        frame_clear_scheduled = true
        vim.schedule(clear_frame_cache)
    end
    return frame_cache
end

local function get_query()
    if query then
        return query
    end
    local ok, parsed = pcall(vim.treesitter.query.parse, "markdown", "((atx_heading) @head) ((setext_heading) @head)")
    if ok then
        query = parsed
    end
    return query
end

local function level_of(node, buf)
    local lvl
    if node:type() == "setext_heading" then
        local underline = node:child(1)
        lvl = (underline and underline:type() == "setext_h1_underline") and 1 or 2
    else
        local marker = node:child(0)
        local text = marker and vim.treesitter.get_node_text(marker, buf) or ""
        lvl = #(text:match("^#+") or "")
    end
    return math.max(1, math.min(6, lvl))
end

local function nested(node)
    local parent = node:parent()
    while parent do
        local kind = parent:type()
        if kind == "block_quote" or kind == "list_item" then
            return true
        end
        parent = parent:parent()
    end
    return false
end

local function scan(buf)
    local tick = vim.api.nvim_buf_get_changedtick(buf)
    local hit = cache[buf]
    if hit and hit.tick == tick then
        return hit, true
    end
    local line_count = vim.api.nvim_buf_line_count(buf)
    local result = { tick = tick, line_count = line_count, heads = {}, head_rows = {} }
    local q = get_query()
    if not q then
        return result, false
    end
    local ok, parser = pcall(vim.treesitter.get_parser, buf, "markdown")
    local trees
    if ok and parser then
        local parsed_ok
        parsed_ok, trees = pcall(parser.parse, parser)
        if not parsed_ok then
            trees = nil
        end
    end
    if not trees then
        return result, false
    end
    for _, tree in ipairs(trees) do
        for _, node in q:iter_captures(tree:root(), buf) do
            if not nested(node) then
                local srow = node:range()
                local lvl = level_of(node, buf)
                result.heads[#result.heads + 1] = { start = srow, level = lvl }
                result.head_rows[srow] = lvl
            end
        end
    end
    cache[buf] = result
    return result, true
end

local function sign_width_of(win, textoff, fold_w, num_w)
    local scl = vim.wo[win].signcolumn or "auto"
    if scl == "no" or scl == "number" then
        return 0
    end
    if scl == "yes" then
        return 2
    end
    local yes_n = scl:match("^yes:(%d+)$")
    if yes_n then
        return tonumber(yes_n) * 2
    end
    local auto_n = scl:match("^auto:(%d+)$")
    local max_w = auto_n and (tonumber(auto_n) * 2) or 2
    return math.max(0, math.min(max_w, textoff - fold_w - num_w))
end

local function gutter(win, buf, line_count)
    local info = vim.fn.getwininfo(win)[1]
    local textoff = info and info.textoff or 0
    local nu = vim.wo[win].number
    local rnu = vim.wo[win].relativenumber
    local has_num = nu or rnu
    local lc = line_count or vim.api.nvim_buf_line_count(buf)
    local num_w = has_num and math.max(vim.wo[win].numberwidth, #tostring(lc) + 1) or 0
    local fc = vim.wo[win].foldcolumn or "0"
    local fold_w = 0
    if fc ~= "0" and fc ~= "" then
        local n = tonumber(fc)
        if n then
            fold_w = math.min(n, math.max(0, textoff - num_w))
        else
            local est_sign = sign_width_of(win, textoff, 0, num_w)
            fold_w = math.max(0, textoff - num_w - est_sign)
        end
    end
    local sign_w = sign_width_of(win, textoff, fold_w, num_w)
    return textoff, fold_w, sign_w, num_w, has_num, nu, rnu
end

local function virt_row(fold_w, sign_w, fill_str, fill_hl, bg_hl, sign_hl)
    if sign_w == 0 then
        return { { fill_str, fill_hl } }
    end
    local chunks = {}
    if fold_w > 0 then
        chunks[#chunks + 1] = { spaces(fold_w), bg_hl }
    end
    chunks[#chunks + 1] = { sign_w >= 2 and "▋ " or "▋", sign_hl }
    chunks[#chunks + 1] = { fill_str, fill_hl }
    return chunks
end

local function merge_ranges(list)
    if #list <= 1 then
        return list
    end
    table.sort(list, function(a, b)
        if a[1] ~= b[1] then
            return a[1] < b[1]
        end
        return a[2] < b[2]
    end)
    local out = { { list[1][1], list[1][2] } }
    for i = 2, #list do
        local cur = list[i]
        local last = out[#out]
        if cur[1] <= last[2] + 1 then
            if cur[2] > last[2] then
                last[2] = cur[2]
            end
        else
            out[#out + 1] = { cur[1], cur[2] }
        end
    end
    return out
end

local function collect_ranges(buf, line_count)
    if line_count <= 0 then
        return {}, {}
    end
    local raw, padded = {}, {}
    for _, w in ipairs(vim.fn.win_findbuf(buf)) do
        if vim.api.nvim_win_is_valid(w) then
            local w0 = vim.fn.line("w0", w)
            local w1 = vim.fn.line("w$", w)
            if w0 < 1 then
                w0 = 1
            end
            if w1 < w0 then
                w1 = w0
            end
            if w1 > line_count then
                w1 = line_count
            end
            local rs, re = w0 - 1, w1 - 1
            raw[#raw + 1] = { rs, re }
            padded[#padded + 1] = { math.max(0, rs - VIEWPORT_PAD), math.min(line_count - 1, re + VIEWPORT_PAD) }
        end
    end
    return merge_ranges(raw), merge_ranges(padded)
end

local function ranges_cover(outer, inner)
    if not outer or #outer == 0 then
        return #inner == 0
    end
    for i = 1, #inner do
        local is, ie = inner[i][1], inner[i][2]
        local ok = false
        for j = 1, #outer do
            if outer[j][1] <= is and outer[j][2] >= ie then
                ok = true
                break
            end
        end
        if not ok then
            return false
        end
    end
    return true
end

local function get_win_cache(win, buf)
    local fc = ensure_frame_cache()
    local tick = vim.api.nvim_buf_get_changedtick(buf)
    local line_count = vim.api.nvim_buf_line_count(buf)
    local wc = fc.wins[win]
    if wc and wc.buf == buf and wc.tick == tick and wc.line_count == line_count then
        return wc
    end
    local _, _, _, num_w, has_num = gutter(win, buf, line_count)
    local blank_num = spaces(num_w)
    local head_prefix = {}
    if has_num then
        for lvl = 1, 6 do
            head_prefix[lvl] = "%C%s%#RenderMarkdownH" .. lvl .. "Bg#" .. blank_num
        end
    end
    wc = {
        buf = buf,
        tick = tick,
        line_count = line_count,
        has_num = has_num,
        head_prefix = head_prefix,
        default_real = has_num and "%C%s%=%l " or "%C%s",
        default_virt = has_num and ("%C%s" .. blank_num) or "%C%s",
    }
    fc.wins[win] = wc
    return wc
end

local function ensure_topfill(win, buf)
    if not win or not vim.api.nvim_win_is_valid(win) or adjusting_topfill[win] then
        return
    end
    buf = buf or vim.api.nvim_win_get_buf(win)
    if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_win_get_buf(win) ~= buf then
        return
    end
    if not rendered[buf] or vim.bo[buf].filetype ~= "markdown" then
        win_views[win] = nil
        return
    end
    local hit = cache[buf]
    if not hit then
        return
    end
    local ok_view, view = pcall(vim.api.nvim_win_call, win, vim.fn.winsaveview)
    if not ok_view or not view then
        return
    end
    local prev = win_views[win]
    if hit.head_rows[view.topline - 1] and view.topfill == 0 and view.skipcol == 0 then
        local first_enter = (prev == nil or prev.buf ~= buf)
        local scrolled_to_head = (prev ~= nil and prev.topline ~= view.topline)
        local jumped_to_top = (prev ~= nil and view.topline == 1 and view.lnum == 1 and prev.lnum > 1)
        if first_enter or scrolled_to_head or jumped_to_top then
            adjusting_topfill[win] = true
            pcall(vim.api.nvim_win_call, win, function()
                vim.fn.winrestview({ topfill = 1 })
            end)
            local ok_after, after = pcall(vim.api.nvim_win_call, win, vim.fn.winsaveview)
            if ok_after and after then
                view = after
            end
            adjusting_topfill[win] = nil
        end
    end
    win_views[win] = {
        buf = buf,
        topline = view.topline,
        topfill = view.topfill,
        lnum = view.lnum,
    }
end

M.statuscolumn_expr = "%!v:lua.require'markdown_heading_divider'.statuscolumn()"

function M.statuscolumn()
    local win = vim.g.statusline_winid
    if not win or not vim.api.nvim_win_is_valid(win) then
        return "%C%s%=%l "
    end
    local buf = vim.api.nvim_win_get_buf(win)
    local wc = get_win_cache(win, buf)
    local virtnum = vim.v.virtnum
    local row = vim.v.lnum - 1

    -- 标题 3 行色块保持最高优先级不变
    if virtnum == 0 and rendered[buf] then
        local hit = cache[buf]
        local lvl = hit and hit.head_rows[row]
        if lvl then
            return wc.has_num and wc.head_prefix[lvl] or "%C%s"
        end
    end

    return virtnum ~= 0 and wc.default_virt or wc.default_real
end

function M.clear(buf)
    if not buf or not vim.api.nvim_buf_is_valid(buf) then
        return
    end
    rendered[buf] = nil
    clear_frame_cache()
    for win, state in pairs(win_views) do
        if state.buf == buf then
            win_views[win] = nil
        end
    end
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
end

-- 检查同一 buffer 所有显示窗口的 (fold_w, sign_w) 是否一致；不一致时返回 nil, nil, false。
local function shared_gutter(buf)
    local wins = vim.fn.win_findbuf(buf)
    local ref_fold, ref_sign = nil, nil
    for _, w in ipairs(wins) do
        if vim.api.nvim_win_is_valid(w) then
            local _, fold_w, sign_w = gutter(w, buf)
            if ref_fold == nil then
                ref_fold, ref_sign = fold_w, sign_w
            elseif fold_w ~= ref_fold or sign_w ~= ref_sign then
                return nil, nil, false, wins
            end
        end
    end
    return ref_fold, ref_sign, ref_fold ~= nil, wins
end

function M.render(buf, win)
    if not buf or not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_buf_is_loaded(buf) then
        return
    end
    if vim.bo[buf].filetype ~= "markdown" then
        M.clear(buf)
        return
    end
    local fold_w, sign_w, consistent, wins = shared_gutter(buf)
    if not consistent then
        -- R4 多窗口回退策略：不同窗口 gutter 不一致时清空 divider，避免 buffer 级 extmark 错位。
        M.clear(buf)
        return
    end

    local scanned, ready = scan(buf)
    if not ready then
        rendered[buf] = nil
        return
    end

    local fill_w = math.max(1, vim.o.columns)
    local raw_ranges, padded_ranges = collect_ranges(buf, scanned.line_count)
    local prev = rendered[buf]
    if prev and prev.tick == scanned.tick and prev.fold_w == fold_w and prev.sign_w == sign_w
        and prev.fill_w == fill_w and ranges_cover(prev.ranges, raw_ranges) then
        for _, w in ipairs(wins) do
            ensure_topfill(w, buf)
        end
        return
    end

    rendered[buf] = {
        tick = scanned.tick,
        fold_w = fold_w,
        sign_w = sign_w,
        fill_w = fill_w,
        ranges = padded_ranges,
    }
    clear_frame_cache()
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

    local heads = scanned.heads
    if #heads > 0 and #padded_ranges > 0 then
        local blank_str = string.rep(" ", fill_w)
        local div_str = string.rep("─", fill_w)
        for i = 1, #heads do
            local head = heads[i]
            local srow = head.start
            local in_range = false
            for j = 1, #padded_ranges do
                if srow >= padded_ranges[j][1] and srow <= padded_ranges[j][2] then
                    in_range = true
                    break
                end
            end
            if in_range then
                local lvl = head.level
                local fg_hl = "RenderMarkdownH" .. lvl
                local bg_hl = fg_hl .. "Bg"
                local sign_hl = fg_hl .. "Sign"
                local num_hl = fg_hl .. "Num"
                local div_hl = fg_hl .. "Div"
                local mark_opts = {
                    number_hl_group = num_hl,
                    priority = 5000,
                }
                if sign_w > 0 then
                    local sign_txt = sign_w >= 2 and "▋ " or "▋"
                    mark_opts.sign_text = sign_txt
                    mark_opts.sign_hl_group = sign_hl
                    mark_opts.cursorline_hl_group = sign_hl
                end
                vim.api.nvim_buf_set_extmark(buf, ns, srow, 0, mark_opts)
                vim.api.nvim_buf_set_extmark(buf, ns, srow, 0, {
                    virt_lines = { virt_row(fold_w, sign_w, blank_str, bg_hl, bg_hl, sign_hl) },
                    virt_lines_above = true,
                    virt_lines_leftcol = true,
                    virt_lines_overflow = "trunc",
                })
                vim.api.nvim_buf_set_extmark(buf, ns, srow, 0, {
                    virt_lines = { virt_row(fold_w, sign_w, div_str, div_hl, bg_hl, sign_hl) },
                    virt_lines_above = false,
                    virt_lines_leftcol = true,
                    virt_lines_overflow = "trunc",
                })
            end
        end
    end
    for _, w in ipairs(wins) do
        ensure_topfill(w, buf)
    end
end

local function redraw_visible()
    clear_frame_cache()
    local ok_api, api = pcall(require, "render-markdown.api")
    local seen = {}
    for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        if not seen[buf] and vim.bo[buf].filetype == "markdown" then
            seen[buf] = true
            rendered[buf] = nil
            if ok_api and api.get(buf) == true then
                M.render(buf, win)
            else
                M.clear(buf)
            end
        end
    end
end

function M.setup(opts)
    if setup_done and not (opts and opts.force) then
        return
    end
    setup_done = true
    rendered = {}
    win_views = {}
    clear_frame_cache()
    vim.api.nvim_clear_autocmds({ group = group })
    vim.api.nvim_create_autocmd("OptionSet", {
        group = group,
        pattern = { "number", "relativenumber", "numberwidth", "signcolumn", "foldcolumn", "statuscolumn" },
        callback = function()
            clear_frame_cache()
            vim.schedule(redraw_visible)
        end,
    })
    vim.api.nvim_create_autocmd("VimResized", {
        group = group,
        callback = function()
            clear_frame_cache()
            vim.schedule(redraw_visible)
        end,
    })
    vim.api.nvim_create_autocmd("WinScrolled", {
        group = group,
        callback = function()
            clear_frame_cache()
            for key in pairs(vim.v.event) do
                local win = tonumber(key)
                if win and vim.api.nvim_win_is_valid(win) then
                    local buf = vim.api.nvim_win_get_buf(win)
                    if vim.bo[buf].filetype == "markdown" and rendered[buf] then
                        M.render(buf, win)
                    else
                        ensure_topfill(win, buf)
                    end
                end
            end
        end,
    })
    vim.api.nvim_create_autocmd({ "CursorMoved", "BufWinEnter" }, {
        group = group,
        callback = function(args)
            if vim.bo[args.buf].filetype ~= "markdown" then
                return
            end
            for _, win in ipairs(vim.fn.win_findbuf(args.buf)) do
                ensure_topfill(win, args.buf)
            end
        end,
    })
    vim.api.nvim_create_autocmd("WinClosed", {
        group = group,
        callback = function(args)
            local win = tonumber(args.match)
            if win then
                win_views[win] = nil
                adjusting_topfill[win] = nil
            end
            clear_frame_cache()
            vim.schedule(redraw_visible)
        end,
    })
    vim.api.nvim_create_autocmd({ "BufWipeout", "BufDelete" }, {
        group = group,
        callback = function(args)
            cache[args.buf] = nil
            rendered[args.buf] = nil
            clear_frame_cache()
            for win, state in pairs(win_views) do
                if state.buf == args.buf then
                    win_views[win] = nil
                end
            end
        end,
    })
end

return M
