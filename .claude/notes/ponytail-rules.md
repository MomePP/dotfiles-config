# Ponytail-style rules (2026-12-13)

- **Choice:** port ponytail 5.4.0's rules (github.com/DietrichGebert/ponytail, `skills/ponytail/SKILL.md`) as `claude-code/instructions/smallest-change.md`, imported by Claude Code's `CLAUDE.md` and OMP's `AGENTS.md`, with a short copy in `omp/rules/subagent-brief.md` for OMP subagents.
- **Why not the plugin:** OMP can install it (`omp plugin install ponytail@ponytail`, Pi extension), but it would run a second rule set beside pstack, its review, audit and task-to-PR skills duplicate `reviewer`, thermos and babysit, and its cost band is Claude Code only (claude-hud covers that).
- **Owner decisions:** tests for risky logic (branch, loop, parser, money, security) override "tests only on request"; `shortcut: <limit>, <when to upgrade>` comments are kept through comment-sicko passes.
- **2026-12-13, rule review:** `smallest-change.md` merged into `claude-code/instructions/coding.md` with the old coding behavior; nothing dropped.
- **Left out:** ponytail's levels (lite/full/ultra); coding behavior's "push back when warranted" already covers ultra. Rules pstack already holds (root-cause fixes, minimal diff, comment only the why) are not repeated.
