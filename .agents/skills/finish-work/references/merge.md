# Merge

1. Only when `ci` is green and the user has approved, merge the PR with a merge commit and delete the feature branch:
   `gh pr merge --merge --delete-branch`. Then run `git fetch --prune` to remove the stale remote-tracking branch.
   When `git worktree list` shows the branch checked out in a worktree other than the main checkout, run both commands from it, skip the rest of this step and run
   [Clean up](../../use-worktree/SKILL.md#clean-up) of `use-worktree` instead.
   Then run `git rev-list --left-right --count <default-branch>...origin/<default-branch>`.
   - If the result is `0 0`, tell the user that local `<default-branch>` is up to date. Do not ask.
   - If the result is `0 N` with `N > 0`, `git symbolic-ref --short HEAD` prints `<default-branch>` in the current
     checkout and `git status --porcelain` is empty, run `git merge --ff-only origin/<default-branch>`, then tell the user that local `<default-branch>` was fast-forwarded by
     `N` commits.
   - Otherwise (ahead, diverged, other branch checked out, dirty tree, missing local branch or a failing command) do not
     touch `<default-branch>`: report what you found and ask the user.
   - Never use a merge commit, rebase or reset on `<default-branch>`.
2. If GitHub refuses because `<default-branch>` moved since the Archive or Finalize step, run [Finalize history](finalize-history.md)
   (this includes the Commands section checks; handle `ci` failures as described there), and tell the user.
3. Never merge without the user's approval.
