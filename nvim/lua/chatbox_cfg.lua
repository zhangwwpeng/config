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
end

return M
