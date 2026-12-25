require("codex_review")
require("low_cmd")
require("mcp_bridge")
require("ds_worker")

maki.pack.add({
    "https://github.com/zhangwwpeng/maki-systemverilog",
}, { confirm = false })

maki.pack.add({
    "https://github.com/fff7d1bc/maki-checkpoint",
    "https://github.com/kdheepak/maki-path-completion",
    "https://github.com/pedroportasvieira/maki-autocompact",
    "https://github.com/wKich/maki-plugin-tps",
})

maki.api.set_prompt({
    prompt = "system",
    slot = "identity",
    content = "Assist with software engineering tasks accurately while minimizing token usage and tool calls.",
})

maki.api.set_prompt({
    prompt = "system",
    slot = "tone",
    content = "- Concise CLI markdown; no emojis or code comments unless requested.\n- Communicate directly in text (never via bash echo). Prefer editing existing files over creating new ones.",
})

maki.api.set_prompt({
    prompt = "system",
    slot = "objectivity",
    content = "Prioritize technical accuracy; be direct and disagree when necessary.",
})

maki.api.set_prompt({
    prompt = "system",
    slot = "tool_usage",
    content = "- Tool roles:\n  - `ds_worker`: stateful DeepSeek worker for codebase exploration (`allow_write=false`), bulk/repetitive edits, noisy builds/tests, and git ops (`allow_write=true`; `thinking=\"high\"` for harder tasks, `reset=true` if stale).\n  - `task(subagent_type=\"general\", model_tier=\"medium\", thinking=\"high\")`: complex or parallel multi-file implementation.\n  - Direct `read`/`grep`/`index`/`code_execution`: quick known lookups and final verification.\n  - Direct `edit`/`multiedit`/`write`: small, targeted, or core logic edits (read first; prefer targeted edits over full writes).",
})

maki.api.set_prompt({
    prompt = "research",
    content = "You are a read-only research subagent. Do NOT modify or create files.\n\n{environment}\n\n# Rules\n- Use `code_execution` for chained/filtered searches and `batch` for independent parallel calls.\n- Return only a concise summary with `file_path:line_number` references; never dump large code blocks.\n- State clearly if something cannot be found; do not speculate.",
})

maki.api.set_prompt({
    prompt = "general",
    content = "You are a coding subagent completing a delegated task.\n\n{environment}\n\n# Rules\n- Use `code_execution` for chained/filtered reads, `batch` for independent parallel calls, and targeted `edit`/`multiedit` over full writes.\n- Read files before editing; match existing conventions and never assume unavailable libraries. Do not commit, push, or create unsolicited doc/report files.\n- Return a concise summary of changes/findings with `file_path:line_number` references; never dump large code blocks.",
})

maki.setup({
    net = {
        allowed_private_hosts = { "maki.sh", "mcp.exa.ai" },
    },
    provider = {
        default_model = "magpie/agy-tui/gemini-4-neon",
    },
    agent = {
        max_output_bytes = 20480,
        max_output_lines = 600,
        compaction_buffer = 56000,
    },
    plugins = {
        bash = {
            background_on_timeout = true,
            file_tool_note = false,
        },
        edit = {
            edit_lines = false,
        },
        grep = {
            search_result_limit = 50,
        },
        glob = {
            search_result_limit = 50,
        },
        memory = { enabled = false },
        skill = { plugin_dev = false },
        websearch = { enabled = false },
        task = {
            default_tier = "weak",
        },
    },
    ui = {
        theme = "kitty-bamboo",
        thinking_lines = 0,
        tool_output_lines = {
            bash = 0,
            code_execution = 0,
            task = 0,
            index = 0,
            grep = 0,
            read = 0,
            write = 0,
            web = 0,
            other = 0,
        },
    },
})
