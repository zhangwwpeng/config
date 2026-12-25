local M = {}

function M.setup()
    require("pi-agent").setup({
        on_qflist_update = function()
            vim.cmd(#vim.fn.getqflist() ~= 0 and "copen" or "cclose")
        end,
    })
end

return M
