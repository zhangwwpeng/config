------------------------------------------------------------------------
-- imselect — macOS 输入法切换
--
-- 依赖 im-select: brew install im-select
-- 按 <C-[> 时记录当前输入法并切到英文，
-- 进入 insert/terminal 时如果之前是中文输入法则恢复。
------------------------------------------------------------------------

local M = {}

M.sources = {
    en = "com.apple.keylayout.Australian",
    zh = "im.rime.inputmethod.Squirrel.Hans",
}

local last_im = nil

--- 获取当前输入法 ID
function M.current()
    local handle = io.popen("im-select 2>/dev/null")
    if not handle then
        return nil
    end
    local result = handle:read("*a")
    handle:close()
    return result:gsub("%s+$", "")
end

--- 切换到指定输入法
function M.switch(source, current_id)
    local id = M.sources[source] or source
    local current = current_id or M.current()
    if current == id then
        return
    end

    if id ~= M.sources.en and current ~= M.sources.en then
        vim.fn.system("im-select " .. M.sources.en) -- mac os must set this
    end
    vim.fn.system("im-select " .. id)
end

--- 当前输入法是否为中文
function M.is_zh(id)
    id = id or M.current()
    return id and id ~= M.sources.en
end

--- 记录当前输入法并切到英文
function M.to_en()
    last_im = M.current()
    if last_im == M.sources["zh"] then
        vim.notify("change to im-en", vim.log.levels.INFO)
        M.switch("en", last_im)
    end
end

--- 如果上次是中文输入法则恢复（先 en 后 zh 强制鼠须管重新激活）
function M.maybe_restore()
    if last_im == M.sources["zh"] then
        local current = M.current()
        if current == M.sources.zh then
            return
        end
        vim.notify("change to im-zh", vim.log.levels.INFO)
        if current == M.sources.en then
            M.switch("zh", current)
        else
            vim.fn.system("im-select " .. M.sources.en .. " && im-select " .. M.sources.zh)
        end
    end
end

--- 启用: 映射 <C-[> 切换输入法，进入 insert 时按需恢复
function M.setup()
    -- 只在 macOS 且装了 im-select 时启用；Linux / 远程机器上什么都不做，避免每次 <Esc> 都起一个失败的 shell
    if vim.fn.has("mac") == 0 or vim.fn.executable("im-select") == 0 then
        M.to_en = function() end
        M.switch = function() end
        return
    end

    vim.keymap.set("i", "<C-[>", function()
        M.to_en()
        return "<Esc>"
    end, { expr = true })

    vim.keymap.set("t", "<C-[>", function()
        M.to_en()
        return "<C-\\><C-n>"
    end, { expr = true })

    vim.api.nvim_create_autocmd("InsertEnter", {
        callback = function()
            M.maybe_restore()
        end,
    })
end

return M
