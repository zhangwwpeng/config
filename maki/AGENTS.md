## Change Workflow

- **Trivial / config / doc**: edit directly; skip workflow unless requested.
- **Small (1-2 files, non-trivial code)**: edit directly (or via `ds_worker(allow_write=true)` if repetitive/verbose) -> `codex_review` -> run tests via `ds_worker(allow_write=true)` (or quick single `bash`) -> **Final Check** (when delegated).
- **Medium+ (3+ files, architecture, core logic, new tools/plugins)**: track stages (`Plan`, `Plan Review`, `Pre-flight`, `Code`, `Review`, `Test`, `Final Check`) in `todo_write` and update after each stage. Final reply must report concrete Review, Test, and Final Check results.
  1. **Plan & Pre-flight (max 2 rounds)**: draft architecture, files, steps, exact verification commands/pass criteria, and verify tools/deps/permissions upfront. Run `codex_review` on the plan; revise on blockers. Present plan when user approval is needed.
  2. **Execute (max 3 rounds)**: implement via `ds_worker(allow_write=true, thinking="high")`, `task(subagent_type="general", model_tier="medium", thinking="high")`, or direct core edits -> `codex_review` on modified files -> verify via `ds_worker(allow_write=true)`. Fix blockers and re-verify; stop on pass, repeated identical failure, or 3 rounds.
  3. **Final Check (mandatory for delegated work)**: before replying, main agent inspects key modified files/diff, review findings, and concrete test output.
