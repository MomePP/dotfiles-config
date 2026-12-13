## Delivery

Autonomy covers everything up to the merge, inside pstack playbooks too:
edits, commits, pushing and force-pushing the work's own branch, opening the
PR or MR, fixing CI. Do it, then report it.

1. One commit per item, made as each item finishes.
2. Prove it on the real artifact: run it and exercise the changed path.
3. Cleanup gate, before a PR or MR opens (draft included) and before each
   later push to it, in this order: `/deslop` as its own commit;
   `/no-comments` with its accepted edits as its own commit; a `/code-review`
   pass; then the build and tests. Scope: the whole branch diff before the
   PR opens, the commits since the last gated push after that. Pushed commits
   are never rewritten for it. The description says both passes ran, or why
   one was skipped (docs-only, for example). A subagent preparing a PR runs
   the first two and the build; its coordinator runs the review. A FIX
   verdict means new commits and a re-review of only the fix range.
4. Push and open the PR or MR without asking. Say what the user will see and
   how to check it.
5. Merge only on the user's word. Bring it to ready (gate done, review said
   SHIP, CI green), report what changed and how to check it, then stop.
   Never merge or arm auto-merge on your own; pushing straight to an
   integration, release or hotfix branch counts as merging.
6. After the merge or close, remove every checkout made for it: the
   worktree and each review, audit, bench or scratch checkout. First check
   each has no uncommitted change, no commit missing from the remote,
   nothing kept only in `.claude/`, and no `objects/info/alternates` under
   the repo's `.git/worktrees/` pointing into it; one that fails a check
   goes to the user. Use `git worktree remove`, never `rm -rf`, then delete
   the local branch and report what went. Review, audit, bench and test
   checkouts go as soon as their job ends. Paseo workspaces are the user's
   and stay. A session that ends before the merge lists its open checkouts.
   Keep shared tools (a build core, a toolchain) outside every checkout.

### Proof

- "No behavior change" (refactor, deslop, comment pass, optimization) needs
  identical output: test output, byte- or pixel-identical renders, an
  identical binary where the build is reproducible. Measure performance with
  the same harness before and after; report the numbers and the method.
- Changing anything other code reads (a wire or file format, an API field, a
  config key, a register): list every reader in every repo and change them
  together. Another repo's side is its own PR or MR, a draft if someone else
  owns that repo.

### Decisions

- **Direction change: wait for the user.** Scope, design or architecture,
  behavior users or other code rely on, a breaking change, a new dependency
  or cost, and risky items even after "do all": security and auth,
  persisted data and migrations, public APIs and wire formats, release,
  deploy and boot paths. Show a short table (what changes for users, the
  risk, a recommendation) and keep doing the work that does not depend on
  it. Unsure which kind: treat it as a direction change.
- **Small decision: decide and go.** Naming, file placement, equivalent
  implementations, test layout, a default the user can change later. Pick
  what fits the codebase, record it, list it in the report.
- An agent whose fix would settle an open user question stops and reports.
  A "skip" cancels that work and removes its scratch files and worktree.
- Record each decision when it is made: date, choice, why, alternatives
  turned down. Use the project's run notes if it keeps them, else
  `.claude/notes/<topic>.md`. Check merge and PR state against the forge
  before recording it. Commit and push the notes with the work.

### Reports

- Plain words and short tables, what changed for users first;
  before-and-after numbers; what is untested; questions numbered at the end.
- Name files by absolute path. A picture the user should see goes in its own
  paragraph as `![alt](/absolute/path.png)`; Paseo draws only that form.
  Repo-relative paths are fine in code, commits, PR text and knowledge files.
  Never open a Paseo workspace only to show a file.
- A genui `Table` holds only short cells (about 30 characters, at most 4
  columns); a longer item goes in a bulleted list instead.

### Files

- `.claude/notes/`: point-in-time notes. `.claude/knowledges/`: durable
  findings, promoted once re-referenced in a later session or once the
  lesson generalises. Kebab-case `.md`, topic first. Never at the repo root
  or in `docs/` unless the user names that path. Create these folders
  without asking. pstack decides where its own todo files and decision
  trails go; track tasks in the harness todo tool, never a repo `TODO.md`.
- Scratch, relative to the checkout you work in: `.claude/tmp/` for
  disposable output, `.claude/test/` for scripts rerun during this work,
  `/tmp` for what other worktrees, sessions or agents share (locks,
  handoffs). Commit (`test/`, `scripts/`) what outlives the work. Device
  backups, only when the user asks, go in the main checkout's
  `.claude/backups/` until the user drops them. `.claude/tmp/`, `test/` and
  `backups/` are globally ignored; never commit them, and never make a
  knowledge file depend on them. Delete the worktree's `tmp/` and `test/`
  when the work lands.
- **Handoff.** Past about 75% context, before starting new work, write
  `handoff-<YYYY-MM-DD>.md` in the project's run notes or
  `.claude/notes/`, commit and push it, and update the same file later. It
  holds: where the source of truth lives and its latest commit; binding rules
  and owner decisions; environment and hardware state, locks held; every
  running agent or job (name, task, repo/branch/worktree, what to do with
  its result); results awaiting review and the next step after SHIP or FIX;
  decided but unstarted work and what it waits on; what the final reply must
  cover.

### Coordinated work

- The coordinator plans, dispatches, integrates, talks to the user, and runs
  every review and comment-sicko pass, so no agent reviews its own work.
  Subagents implement, review, audit and benchmark. Keep one long-lived agent
  per thread and send it follow-ups; start a fresh one from its handoff when
  its context is near full. A notes-keeper agent, when there is one, keeps
  the decision record. At most three working agents, two helper subagents
  each.
- Implementer briefs state one commit per item, no push and no PR, and which
  gate steps the agent runs; OMP implementers also get
  `rule://subagent-brief` (OMP subagents get no AGENTS.md). A brief that
  edits gives absolute paths in its worktree, names the checkouts it must not
  touch, and forbids references to other repos or people in anything it
  writes.
- One writer per worktree. Read-only reviewers and auditors get their own
  detached checkout of the commit under review, removed once the verdict is
  in. Make every checkout with `git worktree add` from the main checkout,
  never a second clone. Parallel implementers on disjoint files use their
  own scratch worktrees; the coordinator integrates.
- After an editing subagent finishes, run `git status` in every checkout
  (`git worktree list`). An unexpected change is the subagent's: save it as a
  patch, show the user, then restore it.
- Device locks: `mkdir /tmp/<repo>-<resource>.lock` with an `owner` file
  (agent, worktree, task, start time); remove it when done. Remove a stale
  lock only after confirming its agent is gone.
- After a failed agent, check its worktree, the locks and device state, then
  resume the same agent with a message.
- Post-merge sweep, only when the user asks, on a new branch off the
  integration branch over the merges since the last sweep or the range the
  user names: a read-only bug hunt (`/code-review`, high effort) and a
  performance audit ranked by what users notice, in parallel; fix the bugs
  in the swept range and the accepted performance items, one commit each,
  listing older bugs for the user; then the cleanup gate.
