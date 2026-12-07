## References to other repos or people → ask first

A link to another repository's issue, pull request, merge request or commit
puts a "mentioned this" line on that item's timeline, under the owner's
account. That happens when the text is pushed or saved, and editing the link
out afterwards does not remove it. (Owner, 2026-12-07: paseo-vibrancy PR #29
linked `RoundRedDot/better-paseo#104` in its description, and the upstream
issue now shows "MomePP mentioned this" with the PR. Nobody asked first.)

Ask the owner before you publish any text that contains one of these:

- an issue, pull or merge request, or commit in another repository, in any
  form: `owner/repo#123`, `group/project!45`, `owner/repo@sha`, or a full
  URL to one;
- an `@`-mention of a person, team or bot;
- a closing keyword aimed at another repository (`Fixes owner/repo#123`).

That covers every text GitHub or GitLab scans for references: commit
messages (the line appears when they are pushed), PR and MR titles and
descriptions, review comments, and issue or discussion comments. Ask for
release notes and tag messages too: the v0.9.0 release notes linked the same
issue and added no line, but they still tie our work to the other project in
public.

- Write the text without the reference, then name each reference you want
  to add, and where, in the report.
- Add it only after the owner says yes.
- References inside the same repository need no question. Neither does a
  project's name in plain words. Beware: on GitHub a bare `#104` links issue
  104 of the repository you are writing in, not the project you mean.
- Files in a repository (READMEs, `.claude/notes/`, `.claude/knowledges/`)
  add no timeline line, even when pushed, and replies in the session are not
  published: both may hold any link.
