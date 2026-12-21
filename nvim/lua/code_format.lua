local M = {}

local format = require("conform")

local uv = vim.uv or vim.loop

-- Walk up from a file looking for a relative path (never escapes the filesystem root).
local function find_up(filename, rel)
    local dir = vim.fs.dirname(filename)
    while dir and dir ~= "" do
        local candidate = dir .. "/" .. rel
        if uv.fs_stat(candidate) then
            return candidate
        end
        local parent = vim.fs.dirname(dir)
        if parent == dir then
            return nil
        end
        dir = parent
    end
    return nil
end

-- Prefer the project's own ruff so its version matches the repo's pinned one.
local function project_ruff(filename)
    for _, rel in ipairs({ ".venv/bin/ruff", "venv/bin/ruff", "env/bin/ruff" }) do
        local path = find_up(filename, rel)
        if path then
            return path
        end
    end
    return "ruff"
end

-- Any ruff config (ruff.toml/.ruff.toml or pyproject [tool.ruff]) sets line width itself.
local function has_ruff_config(filename)
    for _, rel in ipairs({ "ruff.toml", ".ruff.toml" }) do
        if find_up(filename, rel) then
            return true
        end
    end
    local pyproject = find_up(filename, "pyproject.toml")
    if not pyproject then
        return false
    end
    local fd = io.open(pyproject, "r")
    if not fd then
        return false
    end
    local content = fd:read("a")
    fd:close()
    return content ~= nil and content:find("%[tool%.ruff") ~= nil
end

local function ruff_args(_, ctx)
    local args = { "format", "--force-exclude", "--stdin-filename", ctx.filename }
    if not has_ruff_config(ctx.filename) then
        vim.list_extend(args, { "--line-length", "100" })
    end
    table.insert(args, "-")
    return args
end

-- The tree-sitter based sv_format pass runs after svfmt; off for now.
local ENABLE_SV_FORMAT = false

function M.run_all_formatters(done)
    local bufnr = vim.api.nvim_get_current_buf()
    local filetype = vim.bo[bufnr].filetype
    local needs_sv_format = ENABLE_SV_FORMAT and (filetype == "systemverilog" or filetype == "verilog")
    local finished = false

    local function finish(conform_err, conform_did_edit, sv_err, sv_did_edit)
        if finished then
            return
        end
        finished = true

        local errors = {}
        if conform_err then
            errors[#errors + 1] = "conform: " .. tostring(conform_err)
        end
        if sv_err then
            errors[#errors + 1] = "sv_format: " .. tostring(sv_err)
        end

        local did_edit = conform_did_edit == true or sv_did_edit == true
        local combined_err
        if #errors > 0 then
            combined_err = table.concat(errors, "; ")
            vim.notify("format error: " .. combined_err, vim.log.levels.ERROR)
        elseif did_edit then
            vim.notify("format successfully", vim.log.levels.INFO)
        else
            vim.notify("already formatted", vim.log.levels.INFO)
        end

        if done then
            done(combined_err, did_edit)
        end
    end

    format.format({ async = true, bufnr = bufnr }, function(conform_err, conform_did_edit)
        if not needs_sv_format then
            finish(conform_err, conform_did_edit)
            return
        end

        -- This formatter supplements conform even when conform made no edits.
        require("sv_format").format({ bufnr = bufnr }, function(sv_err, sv_did_edit)
            finish(conform_err, conform_did_edit, sv_err, sv_did_edit)
        end)
    end)
end

function M.setup()
    format.setup({
        -- Define your formatters
        formatters_by_ft = {
            lua = { "stylua" },
            python = { "ruff_format" },
            c = { lsp_format = "fallback" },
            cpp = { lsp_format = "fallback" },
            verilog = { "svfmt" },
            systemverilog = { "svfmt" },
            make = { lsp_format = "fallback" },
            bash = { "shfmt" },
            sh = { "shfmt" },
            json = { "jq" },
            jsonc = { "jq" },
            yaml = { "yamlfmt" },
            toml = { "taplo" },
            markdown = { "rumdl" },
            ["_"] = { "trim_whitespace" },
        },
        default_format_opts = {
            lsp_format = "fallback",
        },
        -- Set up format-on-save
        -- format_on_save = { timeout_ms = 500 },
        -- Customize formatters
        formatters = {
            stylua = {
                append_args = { "--indent-type", "Spaces" },
            },
            rumdl = {
                append_args = { "--disable", "MD013", "--config", "MD007.indent = 4" },
            },
            -- Use the project's own ruff (matches its pinned version); when the
            -- project has no ruff config, format at 100 columns instead of 88.
            ruff_format = {
                command = function(_, ctx)
                    return project_ruff(ctx.filename)
                end,
                args = ruff_args,
            },
            -- svfmt: Verible's formatter on slang (~/workspace/svfmt), same flags.
            -- --failsafe_success=false: a file it cannot format safely exits 1,
            -- so conform reports the error and leaves the buffer unchanged.
            -- --verify_convergence=false: skip the second (idempotency) pass;
            -- the raw lexer check still guarantees the token stream is unchanged.
            -- svfmt has no built-in conform formatter, so append_args is not
            -- applied; every flag goes into args.
            svfmt = {
                command = "svfmt",
                args = {
                    "--failsafe_success=false",
                    "--verify_convergence=false",
                    "--column_limit", "120",
                    "-indentation_spaces", "4",
                    "--alignment_group_boundary", "blank-lines-and-separator-comments",
                    "--assignment_statement_alignment=align",
                    "--case_items_alignment=align",
                    "--class_member_variable_alignment=align",
                    "--distribution_items_alignment=align",
                    "--enum_assignment_statement_alignment=align",
                    "--formal_parameters_alignment=align",
                    "--module_parameter_align_commas",
                    "--module_net_variable_alignment=align",
                    "--named_parameter_alignment=align",
                    "--named_parameter_align_closing_parentheses",
                    "--named_port_alignment=align",
                    "--named_port_align_closing_parentheses",
                    "--named_connection_min_spacing=4",
                    "--port_declarations_alignment=align",
                    "--module_port_align_commas",
                    "--struct_union_members_alignment=align",
                    "--formal_parameters_indentation=indent",
                    "--named_parameter_indentation=indent",
                    "--named_port_indentation=indent",
                    "--port_declarations_indentation=indent",
                    "--port_declarations_right_align_packed_dimensions=true",
                    "--max_dimension_padding=3",
                    "--port_declarations_right_align_unpacked_dimensions=true",
                    "--stdin_name", "$FILENAME", "-",
                },
                stdin = true,
            },
        },
    })
end

return M
