## Delivering a change

Every change headed for a PR or MR goes through these steps, whether one
agent does the work or a coordinator runs several:

1. Commit after each item, one commit per item. Long runs can end on a
   budget or rate limit; committed work survives that.
2. Prove it on the real artifact: run it and exercise the changed path.
3. The cleanup gate (pstack policy). Its passes must not change behavior:
   prove that as below, or redo step 2.
4. Push and open the PR or MR without asking (pstack policy), and report
   it. If the change is visible, say what the user will see and how to
   check it on the device or UI.
5. Merge only on the user's word, after their review in the session.
6. Once the PR or MR is merged or closed, remove every checkout made for
   it: the work's worktree and each review, audit, bench or scratch
   checkout. First check each one: no uncommitted change, no commit
   missing from the remote, nothing kept only in `.claude/` (notes,
   flash images), and no other checkout borrowing its git objects (a
   submodule `objects/info/alternates` under the repo's
   `.git/worktrees/` that points into it). A checkout that fails a check
   goes to the user instead. Remove with `git worktree remove`, never
   `rm -rf`, then delete the local branch, and report what was removed. A
   session that ends before the merge lists its open checkouts in its
   report or handoff instead.
   Review, audit, bench and test checkouts go as soon as their job ends,
   not at the merge. Paseo workspaces are the user's and stay; every
   other checkout an agent or subagent made counts here, because the user
   cannot see them (user, 2026-11-27). Keep shared tools (a build core,
   a toolchain) outside every checkout.

A review verdict of FIX means new commits, then a re-review of only the fix
range.

- **Prove that "no behavior change" is true.** Compiling is not proof for
  refactors, deslop, comment passes or optimizations. Show identical output:
  identical test output, byte- or pixel-identical renders, and an identical
  binary where the build is reproducible. Measure performance before and
  after with the same harness, and report the numbers with the method.
- **Shared formats.** Changing anything other code reads (a wire or file
  format, an API field, a config key, a register) means listing every reader
  in every repo and changing them together. Another repo's side is its own
  PR or MR; make it a draft if someone else owns that repo.
- **User decisions.** Sort each decision first:
  - **Direction change: wait for the user's reply.** It changes what the
    work is for or how it is built: scope (adding or dropping a feature),
    the design or architecture, behavior users or other code rely on, a
    breaking change, a new dependency or cost, or a risky item (security
    and auth, persisted data and migrations, public APIs and wire formats,
    release, deploy and boot paths). Risky items stay the user's call even
    after "do all". Present the choice as a short table (what changes for
    users, the risk, a recommendation) and keep doing the work that does
    not depend on it.
  - **Small decision: decide and go.** It stays inside the agreed direction
    and is cheap to undo: naming, file placement, choosing between
    equivalent implementations, test layout, a default the user can change
    later. Take what fits the codebase, or the recommended option, record
    it, and list it in the report. For these, this overrides "if uncertain,
    ask" in coding behavior; the pick is never silent.
  - Unsure which kind it is: treat it as a direction change.
  - An agent whose fix would settle an open user question stops and reports
    instead of fixing.
  - A "skip" cancels that work and removes its scratch files and worktree.
- **Record every decision** when it is made, whoever made it: the date, the
  choice, why, and the alternatives turned down. Use the project's run notes
  if it keeps them (for example a notes branch); otherwise
  `.claude/notes/<topic>.md` in the current worktree, created if missing.
  Check merge and PR state against the forge before recording it. Commit
  the notes with the work and push them with it.
- **Reports to the user.**
  - Plain words and short tables, with what changed for users first.
  - Before-and-after numbers, and what is untested.
  - Questions numbered at the end.

## Coordinated work

When a session runs work through subagents, the main agent coordinates and
the subagents do the work.

- **Roles.**
  - **Coordinator:** plans, dispatches, reads reports, integrates, talks to
    the user, and runs every review and comment-sicko pass itself, so no
    agent reviews its own work.
  - **Subagents:** implement, review, audit and benchmark.
  - Keep one long-lived agent per thread (implementer, bench, notes keeper)
    and send it follow-ups instead of spawning a new one. When its context
    is near full, start a fresh agent from its handoff file.
  - A notes-keeper agent, when there is one, keeps the decision record.
  - Subagents may not see these instructions (OMP subagents get none of
    them). Each brief states the rules that bind it: the absolute worktree
    path, one commit per item, no push, which gate steps it runs, and no
    reference to another repository or person in what it writes (see
    external-references).
- **One writer per worktree.**
  - Read-only reviewers and auditors get their own detached checkout of the
    commit under review. The coordinator removes it once the verdict is in.
  - Every checkout is made with `git worktree add` from the repo's main
    checkout, never with a second `git clone` into a worktrees directory: a
    clone's local branches and stashes are invisible to `git worktree list`
    and to any sweep that relies on it.
  - Parallel implementers on files that don't overlap work in their own
    scratch worktrees and hand back commits or patches. The coordinator
    integrates them once the main tree's writer is done.
- **Shared locks** guard devices. Take one with
  `mkdir /tmp/<repo>-<resource>.lock`, then write an `owner` file inside
  naming the agent, worktree, task and start time; remove the directory
  when done. A lock whose agent is no longer running is stale: confirm that
  before removing it, and never remove a live agent's lock. Builds use the
  `flock` lock of the build-load rule instead.
- **After a failed agent**, check its worktree, the locks and any device
  state, then resume the same agent with a message.
- **Post-merge sweep**, only when the user asks. On a new branch (named per
  the branch-names rule) off the integration branch, covering the merges
  since the last sweep or the range the user names:
  1. In parallel, read-only: a bug hunt (`/code-review`, high effort) and a
     performance audit ranked by what users notice.
  2. Fix the bugs found in the swept range and the performance items the
     user accepts, one commit each. Bugs older than the swept range are
     listed for the user, not fixed.
  3. The cleanup gate over the whole sweep branch.
