local M = {}

local async = vim.async

local showdotfile = false
local src_path = ""

-- 非阻塞执行命令，必须在 vim.async.run() 的 task 内调用
-- vim.system 的 on_exit 是在 fast event 上下文里回调的，直接 await 会让任务在那个上下文里恢复，
-- 之后连 vim.notify / nvim_buf_get_name 都会报 E5560，所以套一层 vim.schedule 回到普通上下文
local function run(cmd)
    local ok, obj = async.pawait(function(done)
        vim.system(cmd, {}, function(obj)
            vim.schedule(function()
                done(obj)
            end)
        end)
    end)

    if not ok then
        -- 起进程就失败了，比如命令不存在
        return false, tostring(obj)
    end

    -- 进程被信号杀掉时 code 是 0、signal 才是非 0，所以两个都要看
    if obj.code ~= 0 or obj.signal ~= 0 then
        local why = ("code %d, signal %d"):format(obj.code, obj.signal)
        return false, obj.stderr ~= "" and obj.stderr or why
    end

    return true
end

local function entry_path_str(path, name)
    return vim.fs.joinpath(path, (name:gsub("/$", "")))
end

-- 列表里每行是相对名字，按 buffer 名拼成绝对路径
local function entry_path(buf, name)
    return entry_path_str(vim.api.nvim_buf_get_name(buf), name)
end

-- 目标目录里已经有同名条目时加 _cpy 后缀，还撞就再叠一个：a.lua、a.lua_cpy、a.lua_cpy_cpy
local function copy_dst_path(dir, name)
    name = (name:gsub("/$", ""))

    local dst = entry_path_str(dir, name)
    while vim.uv.fs_lstat(dst) do
        name = name .. "_cpy"
        dst = entry_path_str(dir, name)
    end

    return dst
end

-- 重新读目录列表（增删改文件后调用），buffer 隐藏着也能刷
local function reload_dir(buf)
    if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_is_loaded(buf) then
        vim.api.nvim_buf_call(buf, function()
            vim.cmd("edit")
        end)
    end
end

function M.record_filepath(args)
    src_path = args
end

function M.copy_file()
    local files = vim.fn.getreg("0")
    if files == "" then
        return
    end

    if src_path == "" then
        vim.notify("Copy: no source directory, yank a file in a directory first", vim.log.levels.WARN)
        return
    end

    local buf = vim.api.nvim_get_current_buf()
    local dst_path = vim.api.nvim_buf_get_name(buf)

    for _, file in ipairs(vim.split(files, "\n", { trimempty = true })) do
        local src = entry_path_str(src_path, file)
        local dst = copy_dst_path(dst_path, file)

        vim.notify("copy file " .. src .. " to " .. dst)

        local ok, err = run({ "cp", "-r", "--", src, dst })
        if not ok then
            vim.notify("Copy failed: " .. src .. "\n" .. err, vim.log.levels.ERROR)
        else
            vim.notify("copy file " .. src .. " to " .. dst .. " done")
        end
    end

    reload_dir(buf)
end

function M.trigger_showdotfile()
    if showdotfile == true then
        showdotfile = false
    else
        showdotfile = true
    end
    vim.cmd("edit")
end

function M.delete_file()
    local buf = vim.api.nvim_get_current_buf()
    local file = vim.api.nvim_get_current_line()
    if file == "" then
        return
    end

    local choice = vim.fn.confirm("Delete " .. file .. "?", "&y\n&n", 2)
    if choice ~= 1 then
        return
    end

    local ok, err = run({ "rm", "-rf", "--", entry_path(buf, file) })
    if not ok then
        vim.notify("Delete failed: " .. file .. "\n" .. err, vim.log.levels.ERROR)
    end

    reload_dir(buf)
end

function M.delete_range_file()
    local buf = vim.api.nvim_get_current_buf()
    local start_line = vim.fn.line("v")
    local end_line = vim.fn.line(".")

    if start_line > end_line then
        start_line, end_line = end_line, start_line
    end

    local files = vim.api.nvim_buf_get_lines(buf, start_line - 1, end_line, false)

    local choice = vim.fn.confirm("Delete " .. #files .. " files?", "&y\n&n", 2)
    if choice ~= 1 then
        return
    end

    local failed = {}
    for _, file in ipairs(files) do
        local ok, err = run({ "rm", "-rf", "--", entry_path(buf, file) })
        if not ok then
            table.insert(failed, file .. ": " .. err)
        end
    end

    if #failed > 0 then
        vim.notify("Delete failed:\n" .. table.concat(failed, "\n"), vim.log.levels.ERROR)
    else
        vim.notify(("Deleted %d files"):format(#files))
    end

    reload_dir(buf)
end

local function format_size(size)
    if size >= 1024 * 1024 * 1024 then
        return string.format("%.1fG", size / (1024 * 1024 * 1024))
    elseif size >= 1024 * 1024 then
        return string.format("%.1fM", size / (1024 * 1024))
    elseif size >= 1024 then
        return string.format("%.1fK", size / 1024)
    else
        return string.format("%dB", size)
    end
end

function M.add_file()
    local dir_buf = vim.api.nvim_get_current_buf()
    local dst_path = vim.api.nvim_buf_get_name(dir_buf)
    vim.ui.input({ prompt = "Name: " }, function(name)
        if not name or name == "" then
            return
        end

        local path = entry_path_str(dst_path, name)
        if name:find("/", 1, true) then
            -- 包含 /，创建目录
            vim.fn.mkdir(path, "p")
        else
            -- 不包含 /，创建文件
            vim.fn.system({ "touch", path })
        end

        reload_dir(dir_buf)
    end)
end

function M.add_range_file()
    local dir_buf = vim.api.nvim_get_current_buf()
    local dst_path = vim.api.nvim_buf_get_name(dir_buf)

    -- 创建临时 buffer
    local tmp_buf = vim.api.nvim_create_buf(false, true)

    vim.api.nvim_buf_set_name(tmp_buf, "New Files")

    -- 当前窗口打开
    local win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, tmp_buf)

    vim.bo[tmp_buf].buftype = "nofile"
    vim.bo[tmp_buf].bufhidden = "wipe"
    vim.bo[tmp_buf].swapfile = false

    -- 关闭时创建文件
    vim.api.nvim_create_autocmd("BufWipeout", {
        buf = tmp_buf,
        once = true,
        callback = function()
            local content = vim.api.nvim_buf_get_lines(tmp_buf, 0, -1, false)
            local failed = {}
            local attempted = false

            for _, file in ipairs(content) do
                if file ~= "" then
                    attempted = true
                    local path = entry_path_str(dst_path, file)
                    if file:find("/", 1, true) then
                        -- 包含 /，创建目录
                        local ok, err = pcall(vim.fn.mkdir, path, "p")
                        if ok then
                            vim.notify("Created dir " .. file)
                        else
                            table.insert(failed, file .. ": " .. tostring(err))
                        end
                    else
                        -- 不包含 /，创建文件
                        local result = vim.fn.system({ "touch", path })
                        if vim.v.shell_error == 0 then
                            vim.notify("Created file " .. file)
                        else
                            table.insert(failed, file .. ": " .. vim.trim(result))
                        end
                    end
                end
            end

            if #failed > 0 then
                vim.notify("Create failed:\n" .. table.concat(failed, "\n"), vim.log.levels.ERROR)
            end
            if attempted then
                vim.schedule(function()
                    reload_dir(dir_buf)
                end)
            end
        end,
    })
end

function M.rename_file()
    local dir_buf = vim.api.nvim_get_current_buf()
    local dst_path = vim.api.nvim_buf_get_name(dir_buf)
    local file = vim.api.nvim_get_current_line()
    if file == "" then
        return
    end

    vim.ui.input({
        prompt = "Rename to: ",
        default = file,
    }, function(new_name)
        if not new_name or new_name == "" or new_name == file then
            return
        end

        local ret = vim.fn.rename(entry_path_str(dst_path, file), entry_path_str(dst_path, new_name))
        if ret == 0 then
            reload_dir(dir_buf)
        else
            vim.notify("Rename failed: " .. new_name, vim.log.levels.ERROR)
        end
    end)
end

-- 两段式改名的临时后缀，取个基本不会撞车的名字
local tmp_suffix = "_xxddxxtmp"

local function rename_path_key(path)
    local parent = vim.uv.fs_realpath(vim.fs.dirname(path))
    if parent then
        return vim.fs.joinpath(parent, vim.fs.basename(path))
    end
    return vim.fs.normalize(path, { plain = true })
end

local function is_moving_target(path, sources)
    if not sources then
        return false
    end
    if sources[path] then
        return true
    end

    local parent = vim.fs.dirname(path)
    local basename = vim.fs.basename(path)
    local folded_name = basename:lower()
    local scan = vim.uv.fs_scandir(parent)
    if not scan then
        return false
    end

    local found_source = false
    while true do
        local name = vim.uv.fs_scandir_next(scan)
        if not name then
            return found_source
        end
        if name:lower() == folded_name then
            if name == basename or not sources[vim.fs.joinpath(parent, name)] then
                return false
            end
            found_source = true
        end
    end
end

function M.range_rename_file()
    local start_line = vim.fn.line("v")
    local end_line = vim.fn.line(".")

    if start_line > end_line then
        start_line, end_line = end_line, start_line
    end

    local dir_buf = vim.api.nvim_get_current_buf()
    local dst_path = vim.api.nvim_buf_get_name(dir_buf)
    local files = vim.api.nvim_buf_get_lines(dir_buf, start_line - 1, end_line, false)

    -- 创建临时 buffer
    local tmp_buf = vim.api.nvim_create_buf(false, true)

    -- 把原文件名放进去
    vim.api.nvim_buf_set_lines(tmp_buf, 0, -1, false, files)

    local win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, tmp_buf)

    vim.bo[tmp_buf].buftype = "nofile"
    vim.bo[tmp_buf].bufhidden = "wipe"
    vim.bo[tmp_buf].swapfile = false

    -- 关闭时执行 mv
    vim.api.nvim_create_autocmd("BufWipeout", {
        buf = tmp_buf,
        once = true,
        callback = function()
            local new_files = vim.api.nvim_buf_get_lines(tmp_buf, 0, -1, false)

            if #new_files ~= #files then
                vim.notify("Number of files changed!", vim.log.levels.ERROR)
                return
            elseif vim.deep_equal(new_files, files) then
                return
            end

            local moving = {}
            for index, old_name in ipairs(files) do
                local new_name = new_files[index]
                local source = entry_path_str(dst_path, old_name)
                if new_name ~= "" and source ~= entry_path_str(dst_path, new_name) then
                    moving[source] = new_name
                end
            end
            if next(moving) == nil then
                return
            end

            local function collision_key(path)
                return vim.o.fileignorecase and path:lower() or path
            end

            local moving_keys, temp_keys, target_keys = {}, {}, {}
            local conflicts = {}
            for source in pairs(moving) do
                local source_path = rename_path_key(source)
                local key = collision_key(source_path)
                moving_keys[key] = moving_keys[key] or {}
                moving_keys[key][source_path] = true
                local temp = source .. tmp_suffix
                temp_keys[collision_key(rename_path_key(temp))] = true
                if vim.uv.fs_lstat(temp) then
                    table.insert(conflicts, "Temporary path already exists: " .. temp)
                end
            end
            for _, new_name in pairs(moving) do
                local target = entry_path_str(dst_path, new_name)
                local path_key = rename_path_key(target)
                local key = collision_key(path_key)
                if target_keys[key] then
                    table.insert(conflicts, "Duplicate target: " .. new_name .. " / " .. target_keys[key])
                elseif temp_keys[key] then
                    table.insert(conflicts, "Target conflicts with a temporary path: " .. new_name)
                elseif vim.uv.fs_lstat(target) and not is_moving_target(path_key, moving_keys[key]) then
                    table.insert(conflicts, "Target already exists: " .. new_name)
                end
                target_keys[key] = new_name
            end
            if #conflicts > 0 then
                table.sort(conflicts)
                vim.notify("Rename refused:\n" .. table.concat(conflicts, "\n"), vim.log.levels.ERROR)
                return
            end

            local failed = {}
            local tmp_paths = {}

            -- 先全部改成临时名，避免 a->b、b->a 这种互换互相覆盖
            for _, old_name in ipairs(files) do
                local source = entry_path_str(dst_path, old_name)
                if moving[source] then
                    local tmp_path = source .. tmp_suffix
                    local result = vim.fn.system({ "mv", source, tmp_path })

                    if vim.v.shell_error == 0 then
                        tmp_paths[old_name] = tmp_path
                    else
                        table.insert(failed, old_name .. ": " .. vim.trim(result))
                    end
                end
            end

            -- 再改成新名字
            for i, old_name in ipairs(files) do
                local tmp_path = tmp_paths[old_name]

                if tmp_path then
                    local new_name = new_files[i]
                    local result = vim.fn.system({ "mv", tmp_path, entry_path_str(dst_path, new_name) })

                    if vim.v.shell_error == 0 then
                        vim.notify("Renamed " .. old_name .. " -> " .. new_name)
                    else
                        table.insert(failed, old_name .. " -> " .. new_name .. ": " .. vim.trim(result))
                    end
                end
            end

            if #failed > 0 then
                vim.notify("Rename failed:\n" .. table.concat(failed, "\n"), vim.log.levels.ERROR)
            end
            vim.schedule(function()
                reload_dir(dir_buf)
            end)
        end,
    })
end

function M.setup()
    vim.api.nvim_create_autocmd("User", {
        pattern = "DirReadPost",
        callback = function(args)
            vim.api.nvim_buf_call(args.buf, function()
                if not showdotfile then
                    vim.cmd([[silent keeppatterns g/^\./d _]])
                end
            end)
        end,
    })

    local ns = vim.api.nvim_create_namespace("my.dir.classify")
    -- local glyph = {
    --     fifo = " |",
    --     socket = " =",
    --     char = " %",
    --     block = " #",
    -- }
    vim.api.nvim_set_decoration_provider(ns, {
        on_win = function(_, _, buf)
            return vim.bo[buf].filetype == "directory"
        end,
        on_range = function(_, _, buf, start_row, _, end_row, end_col)
            local last_row = end_col == 0 and end_row - 1 or end_row
            -- 契约上 end_row 不会越过 (line_count, 0)，这里夹一下纯属防御：
            -- 取行用 strict_indexing=true，越界会抛 E5108。
            last_row = math.min(last_row, vim.api.nvim_buf_line_count(buf) - 1)
            if last_row < start_row then
                return
            end

            local dir = vim.api.nvim_buf_get_name(buf)
            local names = vim.api.nvim_buf_get_lines(buf, start_row, last_row + 1, true)
            for row = start_row, last_row do
                local name = names[row - start_row + 1]
                local path = entry_path_str(dir, name)
                local stat = vim.uv.fs_lstat(path) or {}
                -- local exe = stat.type == "file" and bit.band(stat.mode, tonumber("111", 8)) ~= 0
                -- local char = glyph[stat.type] or (exe and " *")
                local size = stat.size and format_size(stat.size) or "-"
                local mtime = stat.mtime and os.date("%Y-%m-%d %H:%M:%S", stat.mtime.sec) or ""
                local info = string.format("%8s  %s", size and tostring(size) or "-", mtime)

                vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {
                    virt_text = { { info, "Comment" } },
                    virt_text_pos = "right_align",
                    ephemeral = true,
                })
                -- if char then
                --     vim.api.nvim_buf_set_extmark(buf, ns, row, #name, {
                --         virt_text = { { char, "dimmed" } },
                --         virt_text_pos = "overlay",
                --         ephemeral = true,
                --     })
                -- end
                if stat.type == "link" then
                    local target = vim.uv.fs_readlink(path) or "?"
                    vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {
                        virt_text = { { "-> " .. target, "dimmed" } },
                        virt_text_pos = "eol",
                        ephemeral = true,
                    })
                end
            end
            -- on_range 允许返回 skip_row 整数，让 nvim 跳过已处理的行；
            -- 但当前 lua_ls 的 nvim 类型注解只声明了 boolean?，故这里是误报，压掉即可
            ---@diagnostic disable-next-line: return-type-mismatch
            return last_row + 1
        end,
    })

    vim.api.nvim_create_autocmd("TextYankPost", {
        callback = function()
            -- 只在目录列表里 yank 才记源目录，在普通文件里 yank 会记成文件路径
            local buf = vim.api.nvim_get_current_buf()
            if vim.bo[buf].filetype == "directory" then
                require("dir").record_filepath(vim.api.nvim_buf_get_name(buf))
            end
        end,
    })
end

return M
