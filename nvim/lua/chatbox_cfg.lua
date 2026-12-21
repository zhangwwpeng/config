local M = {}

function M.setup()
    require("pi-agent").setup({
        chatbox = {
            enabled = true,
            default_keymaps = false, -- keymaps.lua 统一绑定
            on_hide_others = function()
                require("terminal").hide_float()
                require("agent").hide_float()
            end,
        },
    })

    -- 常驻：启动后打开右侧 chatbox，但不抢焦点。失败（窗口太小）只提示。
    vim.schedule(function()
        pcall(function()
            require("pi-agent.chatbox").open()
        end)
    end)
end

return M
