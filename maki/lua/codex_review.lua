local MODEL_SPEC = "magpie/codex/gpt-6.3-astra"
local REVIEW_SYSTEM_PROMPT = [[
You are a strict read-only Plan/Code Review agent. Do NOT modify files.
Inspect the referenced files, git diff, or plan directly with your read-only tools.
Report only concrete bugs, edge cases, architectural flaws, or regressions with `file_path:line_number` citations and brief fixes.
Skip style nits and praise. If no real issues are found, reply only `LGTM`.
]]

maki.api.register_tool({
  name = "codex_review",
  kind = "search",
  audiences = { "main" },
  description = [[
Run a read-only Plan Review or Code Review subagent pinned to Codex (magpie/codex/gpt-6.3-astra).
Pass modified file paths (or plan text) and intent; returns concrete bugs, edge cases, and regressions.
]],
  schema = {
    type = "object",
    properties = {
      prompt = { type = "string", description = "Detailed review prompt (files, diff/plan, and intent)", required = true },
      description = { type = "string", description = "Short 3-5 word review title" },
      thinking = { type = "string", description = "Thinking effort: low, medium (default), high, xhigh" },
    },
  },
  handler = function(input, ctx)
    if not input.prompt or input.prompt == "" then
      return { llm_output = "error: prompt is required", is_error = true }
    end

    local tools, terr = maki.agent.tools(ctx, {
      audience = "general_sub",
      spec = MODEL_SPEC,
      only = { "read", "index", "grep", "glob", "list", "bash" },
    })
    if not tools then
      return { llm_output = "error: " .. tostring(terr), is_error = true }
    end

    local sys_prompt = REVIEW_SYSTEM_PROMPT .. "\nWorking directory: " .. tostring(maki.uv.cwd())

    local sess, serr = maki.agent.session(ctx, {
      model_spec = MODEL_SPEC,
      thinking = input.thinking or "medium",
      system = sys_prompt,
      tools = tools,
      audience = "general_sub",
      name = input.description or "Codex Review",
    })
    if not sess then
      return { llm_output = "error: " .. tostring(serr), is_error = true }
    end

    local res, rerr = sess:prompt(input.prompt)
    sess:close()
    if not res then
      return { llm_output = "error: " .. tostring(rerr), is_error = true }
    end

    return {
      llm_output = res.text or "",
      annotation = "codex",
    }
  end,
})
