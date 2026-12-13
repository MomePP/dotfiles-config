---
description: Branch naming; read before creating a branch or worktree branch
condition: '\bgit(\s+-[Cc]\s*\S+)*\s+(switch\s+(-c|-C|--create)|checkout\s+-[bB]|branch\s+(-[mM]\s+)?[^-\s|>&;]|worktree\s+add\s.*-[bB]\s|flow\s)|"branchName"'
scope: "tool:bash, tool:eval, tool:create_workspace"
---

Before creating a branch, run `git config --get-regexp '^gitflow\.'`. If it
prints anything, its prefixes are the convention (`feature/`, `bugfix/`,
`release/`, `hotfix/`, `support/`); never copy a prefix from `git branch -a`,
which can hold one-off outliers. Record the base the way the repo does:
`git config gitflow.branch.<full-branch-name>.base develop` (`hotfix/*` uses
the `gitflow.branch.master` branch).

`feature/` adds capability, `bugfix/` repairs behavior on develop, `hotfix/`
repairs a release and branches from master. For mixed work, pick by what the
merge is for and say which you chose: renaming an unpushed branch is cheap,
renaming one with an open PR or MR is not.
