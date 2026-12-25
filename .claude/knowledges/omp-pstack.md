# OMP runs pstack (via MomePP/pstack-omp)

OMP (driven through Paseo) uses Lauren Tan's pstack as its workflow instead of
superpowers. Claude Code uses `pstack@pstack-claude` directly. The two share
rule fragments.

## Pieces

| Piece | Where | What |
|---|---|---|
| Plugin repo | `github.com/MomePP/pstack-omp` (public, personal use), checkout `~/Developer/llm-stuff/pstack-omp` | OMP marketplace `pstack-omp`, plugin `pstack`, `source: ./plugin` |
| Skills | `plugin/skills/` | Copied verbatim from `michael-denyer/pstack-claude` release tags by `scripts/sync.sh`. Never hand-edited. |
| Routing rule | `plugin/rules/pstack-routing.md` (`alwaysApply`) | Route multi-file / design / unknown-cause bug / perf work through `skill://poteto-mode`; inline Claude→OMP translations; playbook steps go into `todo`, skipped steps are `drop`ped with a stated `skip: <reason>` |
| Mapping rule | `plugin/rules/pstack-omp-tools.md` (`rule://pstack-omp-tools`) | Full Claude Code → OMP table (`Agent`→`task`, `AskUserQuestion`→`ask`, `TodoWrite`→`todo`, transcripts→`~/.omp/agent/sessions`, …) |
| Agents | `plugin/agents/poteto-agent.md` (`autoloadSkills: [poteto-mode]`), its model-pinned copies `poteto-{opus,sonnet,haiku}` and `task-{opus,sonnet,haiku}`, the two thermo-nuclear reviewers, `comment-sicko.md` | `comment-sicko` is copied verbatim by `sync.sh`; the rest are hand ports. Marketplace installs do surface plugin `agents/` and `rules/` on omp 18.5.0 |
| Port baseline | `port.lock.json` | Upstream tag and blob of each hand-ported file (`plugins/pstack/agents/*`, `omp/`, `hooks/session-start-context.md`, `omp-tools.md`). `sync.sh` prints `port:` for a blob that differs; `scripts/sync.sh --ack <tag>` records a port. |
| Gate | `scripts/check.sh` | Fails on: no skills, skill without `name`/`description`, unknown `pstack:` agent or skill ref, rule/agent `skill://` or `autoloadSkills` ref with no skill, a pinned agent body that differs from its base, a panel list in `pstack-omp-tools` that differs from upstream's generated `codex-tools.md` list, invalid catalog/lock JSON, catalog without version |
| Version | `.omp-plugin/marketplace.json` | `<pstack-claude VERSION>-omp.<n>`: new upstream VERSION → `.1`; new upstream commit, same VERSION → `n+1`; local changes → bump `n` by hand. `omp plugin upgrade` only sees catalog version changes. |

Why skills stay verbatim: every other OMP port (negoro26, Zukitata03, Jrecos,
cang-pham) rewrote skill text and their upstream syncs broke. Unedited files
sync as a plain copy; translation happens at runtime through the two rules.
pstack-claude's own Pi extension is not used: it duplicates OMP's
`task`/`ask`/heartbeat tools.

## Sync chain (no manual step unless the gate fails)

1. `sync.yml` runs daily (and on `workflow_dispatch`): `sync.sh` to the latest
   `v*` tag, `check.sh`, then `peter-evans/create-pull-request@v8` opens
   `sync/pstack-claude` → `main`. Gate fail → draft PR, no auto-merge. A
   `port:` line (upstream changed a hand-ported file since `port.lock.json`)
   → PR stays open, auto-merge off, body links the upstream compare.
2. The PR is opened with secret `SYNC_TOKEN` (fine-grained PAT, this repo only,
   Contents + Pull requests read/write). A PR opened with `GITHUB_TOKEN` does
   not start `check` without maintainer approval, so it would never merge.
   Missing secret → falls back to `GITHUB_TOKEN` (manual approval). Expired
   token → PR step fails; renew and update the secret.
3. Gate pass → `gh pr merge --auto --squash`. GitHub merges once the required
   `check` passes. Repo settings: Allow auto-merge, delete head branches;
   ruleset `main` requires status `check` (GitHub Actions, integration 15368),
   blocks deletion and force-push, Repository admin bypasses (direct pushes to
   `main` work, shown as bypassed).
4. OMP `marketplace.autoUpdate: auto` (`~/.omp/agent/config.yml`) upgrades the
   plugin at next OMP start (catalogs older than 24h refreshed first). Applies
   to every marketplace plugin, not just pstack.

When the gate fails, fix on `main` and rerun the workflow: each run rebuilds
`sync/pstack-claude` from `main`, so commits pushed to that branch are lost.
To clear a `port:` hold, port the change, run `scripts/sync.sh --ack <tag>`,
and commit `port.lock.json` with it; the push to `main` reruns the sync,
which arms auto-merge. A port that needs the new skills (e.g. a panel list
the gate compares with them) goes in one PR on top of `scripts/sync.sh <tag>`
instead (as #45 did for v0.9.157); the next run closes the sync PR as empty.
`check.yml` runs on push to `main` and on PRs, with `actions/checkout@v7`
(Node 24).

## Dotfiles side

- `claude-code/CLAUDE.md` is only `@~/.config/claude-code/instructions/*.md`
  imports. Fragments: `workflow-pstack` (Claude only); `pstack-policy`
  (autonomy limits, ask-before-push, cleanup gate), `artifacts`,
  `branch-names`, `edit-retries`, `subagent-worktrees`, `coding-behavior`,
  `context-handoff`, `delivery` (change pipeline, decisions, coordinated
  work, sweep), `hardware` (conditional) (shared).
- `omp/AGENTS.md` (symlinked as `~/.omp/agent/AGENTS.md`, which shadows any
  `~/.claude/CLAUDE.md` in OMP) has only the OMP harness mapping plus the
  shared imports. OMP subagents get none of `AGENTS.md`, imports included
  (probed 2026-11-02 with `sonic` and `task` agents: no `## Artifacts`
  heading), despite `omp://tools/task.md` saying imported text passes
  through. The rules implementer subagents need live in
  `omp/rules/subagent-brief.md` (linked to `~/.omp/agent/rules/`,
  `alwaysApply`, `agents: [task, task-*, poteto-*, sonic, sub]`, so the main
  session doesn't load it).
- Shared rules are two always-on fragments, `claude-code/instructions/coding.md`
  and `delivery.md`. Command-bound rules (branch names, build load, CI
  minutes, hardware, external references) are OMP TTSR rules in `omp/rules/`
  (`condition` regex, `scope` on bash/eval): OMP injects one the first time a
  tool call matches, subagents included; `claude-code/hooks/command-rules.sh`
  denies the first matching Bash call per session with the same text.
- `omp/extensions/shell-guard.ts` feeds each command to the two
  `claude-code/hooks/deny-*.sh` scripts through bash: Git for Windows' on
  Windows, where a `.sh` file does not start and `bash` may be WSL's. Until
  2026-12-26 a script that failed to start counted as "allowed", so the guard
  did nothing there; now a command it cannot check is blocked, in Claude too
  (exit 2). The scripts read the command through base64, since jq on Windows
  writes LF as CRLF and dropping every CR hides a command after `\<CR>`.
  `.gitattributes` keeps the scripts LF in a Windows checkout. Tests:
  `node omp/extensions/shell-guard.test.ts` and
  `claude-code/hooks/deny-shell-commands.test.sh`.
- pstack policy (`claude-code/instructions/delivery.md`): autonomy up to
  the merge (edits, commits, push, force-push of the work's own branch,
  opening a PR/MR, fixing CI); merging and arming auto-merge wait for the
  user. Cleanup gate before every PR/MR: `/deslop`, `/no-comments`, then a
  `/code-review` pass.
- `modelRoles` `opus`, `sonnet`, `haiku` back the model-pinned agents
  `task-<alias>` and `poteto-<alias>` in pstack-omp, which stand in for the
  per-item `model` field OMP 18.8.2 removed from `task`. `fable` has no agent
  (pstack-omp #43): its role runs on `opus` at `effort: "hi"`. Panels
  (`arena`, `interrogate` since upstream 0.9.140) need the aliases to point
  at different models to stay diverse.
- Runtime: `superpowers@superpowers-dev` disabled, `pstack@pstack-omp`
  installed; no context tool (lean-ctx removed 2026-10-23, OMP native tools).

Revert to superpowers in OMP: restore the pre-pstack `omp/AGENTS.md` from git,
`omp plugin enable superpowers@superpowers-dev`,
`omp plugin disable pstack@pstack-omp`.

## Gotchas

- Quitting and reopening Paseo resumes each OMP agent's transcript but rebuilds
  its system prompt from disk, so plugin and AGENTS.md changes apply from the
  next turn. Earlier turns are not redone; start a new agent for a clean test.
- Without an explicit model rule the agent dispatched panel reviewers with
  `model: null`, collapsing the panel to one model. The inline translation in
  the routing rule fixed it; keep it there, not only in the rulebook rule.
- Without the todo rule the agent followed a playbook's substance but skipped
  process steps silently.
- In workflow YAML, a plain `run:` scalar containing ` #` is cut off as a
  comment; use a block scalar (`run: |`).
- Rulesets with required status checks also block creating matching branches
  unless `do_not_enforce_on_create` is set.
- Cost: Actions and autoUpdate use no model tokens. In sessions, the always-on
  rule + AGENTS.md is ~1.5k tokens (cached); `poteto-mode` adds ~6–7k when
  routed; subagents and 3-model panels are the real spend.
