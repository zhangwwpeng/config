-- Claude Code 全屏终端
local M = {}

local function running()
    local cc = package.loaded["claudecode"]
    return cc ~= nil and cc.state ~= nil and cc.state.server ~= nil
end

function M.start()
    require("terminal").hide_float()
    require("claude_cfg").setup()
    require("claudecode.terminal").open()
    require("imselect").switch("zh")
end

function M.toggle()
    if not running() then
        M.start()
    elseif require("claude_cfg").in_win() then
        M.hide_float()
    else
        require("terminal").hide_float()
        require("claudecode.terminal").open()
    end
end

function M.send_selection()
    if not running() then
        vim.notify("请先用 <leader>ac 启动 Claude Code", vim.log.levels.WARN)
        return
    end
    require("terminal").hide_float()
    vim.cmd("ClaudeCodeSend")
end

function M.hide_float()
    if running() and require("claude_cfg").visible() then
        require("claude_cfg").hide()
    end
end

return M
