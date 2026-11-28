-- omp_server —— 给 omp 的 /neovide 用的 pi-agent socket server（只起 socket，不开浮窗）。
--
-- socket 名由 omp 侧决定：每个 omp 进程用 /tmp/omp-<pid>.sock（见
-- ~/.config/omp/extensions/neovide.ts），nvim 只是把同一个路径 bind 出来。
-- 名字按进程分开，所以多个 omp 同时开着也不会抢同一条线，也不需要「谁接管 socket」那一套。
--
-- 调进来的时机：neovide 用
--   -c "lua require('omp_server').ensure(vim.env.PI_AGENT_SOCKET)"
-- 此时 init.lua 里的 vim.pack.add 可能还没把 pi-agent 放进 runtimepath，所以带重试等待。
local M = {}

local RETRY_MS = 200
local RETRY_LIMIT = 100 -- 约 20s，够 vim.pack.add 装完插件

---@param path string
---@return boolean? alive
---@return string? detail
local function hosted(path)
    local ok, chan = pcall(vim.fn.sockconnect, "pipe", path, { rpc = false })
    if not ok then
        return false, tostring(chan)
    end
    if type(chan) ~= "number" or chan <= 0 then
        return nil, "sockconnect 返回 " .. tostring(chan)
    end

    pcall(vim.fn.chanclose, chan)
    return true
end

local function start(Pi, path)
    local function inspect()
        return vim.uv.fs_lstat(path)
    end

    local node, err, code = inspect()
    if not node and code ~= "ENOENT" then
        return nil, err
    end
    if node then
        if node.type ~= "socket" then
            return nil, "路径已被非 socket 文件占用"
        end
        local alive, detail = hosted(path)
        if alive then
            vim.notify("[omp] " .. path .. " 已有 nvim 在托管", vim.log.levels.INFO)
            return path
        end
        if alive == nil or not detail:match("^Vim:connection failed: connection refused$") then
            return nil, "无法确认 socket 已失效：" .. detail
        end

        local current = inspect()
        if not current or current.dev ~= node.dev or current.ino ~= node.ino or current.type ~= "socket" then
            return nil, "探测后 socket 节点已变化"
        end
        local _, rename_err = os.rename(path, path .. ".stale." .. vim.fn.getpid())
        node, err, code = inspect()
        if node or code ~= "ENOENT" then
            return nil, rename_err or err or "路径已被占用"
        end
    end

    require("pi_agent_cfg").setup()
    local server = require("pi-agent.server")
    node, err, code = inspect()
    if node or code ~= "ENOENT" then
        return nil, err or "路径已被占用"
    end
    local listener = server.new(path, Pi.on_connect, Pi.on_disconnect, Pi.on_message)
    Pi.socket_path = path
    Pi.server = listener
    vim.notify("[omp] pi-agent socket: " .. path, vim.log.levels.INFO)
    return path
end

local function report(path, err)
    vim.notify("[omp] " .. path .. "：" .. err, vim.log.levels.ERROR)
    return nil, err
end

--- 起（或复用）指定路径的 pi-agent server；不打开浮窗。
---@param path? string
---@return string? sock
---@return string? err
function M.ensure(path)
    if path == nil or path == "" then
        path = vim.env.PI_AGENT_SOCKET
    end
    if not path or path == "" then
        return report("pi-agent", "缺少 socket 路径")
    end
    if path:sub(1, 1) ~= "/" then
        return report(path, "socket 路径必须是绝对路径")
    end

    local attempts = 0
    local function ensure_ready()
        local ok, Pi = pcall(require, "pi-agent")
        if not ok then
            attempts = attempts + 1
            if attempts < RETRY_LIMIT then
                vim.defer_fn(ensure_ready, RETRY_MS)
                return nil, "pi-agent 未就绪，稍后重试"
            end
            return report(path, "pi-agent 未就绪：" .. tostring(Pi))
        end

        if Pi.server ~= nil then
            if Pi.socket_path == path then
                return path
            end
            return report(path, "本 nvim 已在托管 " .. tostring(Pi.socket_path))
        end

        local lock = path .. ".lock"
        local acquired, lock_err = vim.uv.fs_mkdir(lock, tonumber("700", 8))
        if not acquired then
            return report(path, "无法获取 socket 路径锁：" .. lock_err)
        end
        local started, sock, err = pcall(start, Pi, path)
        local released, release_err = vim.uv.fs_rmdir(lock)
        if not released then
            vim.notify("[omp] 无法释放 socket 路径锁：" .. release_err, vim.log.levels.ERROR)
        end
        if not started or not sock then
            return report(path, tostring(err or sock))
        end
        return sock
    end

    return ensure_ready()
end

return M
