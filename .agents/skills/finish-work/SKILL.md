---
name: finish-work
description: 'Finish a Story, spec, bug fix or chore after its implementation is reviewed: clean up history and create the PR, wait for CI, read PR review findings, finalize history (autosquash and rebase on origin/<default-branch>), archive the OpenSpec change for implement-story and implement-spec, and merge. Also holds the Worktree procedure that the workflow skills use to create their branch. Use when it is time to push, open or update the PR, finalize, archive, or merge.'
---

# Finish a Story, Spec, Bug Fix or Chore

Procedures for the Create PR, Archive (`implement-story` and `implement-spec`) or Finalize (`write-spec`, bug fixes and chores), and Merge steps of the `implement-story`, `write-spec`, `implement-spec`, `fix-bug`, `do-chore` and `setup-repository` workflow skills. The approval gates stay in those skills. It also holds the Worktree procedure that their branch step uses. Every step runs on Sonnet 5.5 in the main session, except the commit review, which runs in the `reviewer` subagent pinned to Opus 5.5, so run the model and agent check of the workflow skill in use first. For `setup-repository`, "the Implement step" below means its step 3 (Branch and commit). For `write-spec`, "the Implement step" means a fixup commit on the change's files for a fix that does not change their meaning (anything else goes back to its steps 4 to 6), and "the Review step" means the reviewer-only pass that step 7 of `write-spec` describes.

## Create PR

Before creating the PR, clean up the history into atomic commits:

1. Create a backup: `git branch -f backup/<branch>` (`-f` so a stale backup never blocks).
2. Rewrite the history, for example by squashing fixups and rewording.
3. Verify the content is unchanged: `git diff backup/<branch> HEAD` must be empty.
   If it is not, run `git reset --hard backup/<branch>` and retry.
4. Run the [commit check](#commit-check). If it fails, rewrite the history to fix every reported commit, repeat
   sub-step 3 against the same backup, and run the commit check again. Repeat until it passes. If a rewrite breaks the
   content, run `git reset --hard backup/<branch>`.
5. Have the custom `reviewer` subagent
   ([.github/agents/reviewer.agent.md](../../../.github/agents/reviewer.agent.md)), pinned to Opus 5.5, do a commit
   review of the cleaned-up history against `origin/<default-branch>`. No `/model` switch is needed, so start it
   automatically. If it reports a CRITICAL or MAJOR finding (verdict REQUEST CHANGES), rewrite the history again to fix
   it, repeat sub-steps 3 and 4 against the same backup, and run the commit review again. Repeat until no CRITICAL or
   MAJOR finding remains, and tell the user about any MINOR findings when you give the PR URL. If a rewrite breaks the
   content, run `git reset --hard backup/<branch>`.
6. Delete the backup: `git branch -D backup/<branch>`.

Then push the feature branch and create a PR targeting `<default-branch>`. If the branch was already pushed, push with
`git push --force-with-lease --force-if-includes`.

Fill out `.github/pull_request_template.md` and use it as the PR body. `gh pr create` ignores the template when given
a body, so read the file, fill it out and pass it on stdin with `gh pr create --base <default-branch> --title "<title>" --body-file -`:

- Fill every section from the branch's commits, diff and linked issue. Write `n/a` in a section that does not apply,
  for example Screenshots / evidence for a change without visible output, or Related issues for a chore without an
  issue.
- Use `Closes #<number>` for the issue. For a Story (`implement-story` or `implement-spec`), also name the OpenSpec change.
- For a spec PR (`write-spec`), mark Story as the type of change, use `Refs #<number>` for the Story and never `Closes`,
  so the Story stays open. Name the OpenSpec change in the Description and tick the OpenSpec item of the Checklist.
- Tick a checkbox only if it is true for the branch. Leave an item that does not apply unticked and write `n/a` after
  it. Under Testing steps, name the checks you ran. If no Commands are configured, leave the Commands item unticked
  with `n/a` and say so under Testing steps.
- Remove every HTML comment. Before creating the PR, check the body for `<!--` and for placeholders such as
  `<number>`.

Whenever you create a PR, always give the user its URL in this form: `🔀 PR: <url>`.

After the first push, do not rewrite the history during review. Fix CI failures and valid review findings with
`git commit --fixup=<sha>` commits targeting the commit they belong to, and push them normally, so the user can
review incremental changes. If a later commit also changed the same lines, target the latest of them (find it with
`git blame`), so the autosquash replays without conflicts. They are squashed in [Finalize history](#finalize-history).
Never reword `fixup!` subjects (autosquash matches on them). A finding that is a new logical change, not belonging to an existing commit, gets a normal
atomic commit with the `git-commit` skill instead.

After every push, check the PR description against the branch. If a section is no longer accurate, update it with
`gh pr edit <n> --body-file -`, following the same rules as above.

### Wait for CI

Wait with `gh pr checks <n> --watch`. Right after a push it may report "no checks reported" before the run registers;
wait briefly and retry, it is not a failure. If `ci` fails, get the run id from `gh run list --branch <branch> --limit 1`
(or the link printed by `gh pr checks`), read the log with `gh run view <run-id> --log-failed`, return to the Implement step
of the workflow skill in use and fix it with fixup commits. Do the same after pushing fixes for review findings.

### Read review findings

When the user reports the PR review is done, read the findings:

- Review summaries and PR comments: `gh pr view <n> --json reviews,comments`.
- Inline review threads (skip those with `isResolved: true`; if `hasNextPage` is true, tell the user that some threads
  were not read):

  ```bash
  gh api graphql -F owner='{owner}' -F repo='{repo}' -F n=<n> -f query='
    query($owner: String!, $repo: String!, $n: Int!) {
      repository(owner: $owner, name: $repo) {
        pullRequest(number: $n) {
          reviewThreads(first: 100) {
            pageInfo { hasNextPage }
            nodes { isResolved path line comments(first: 50) { nodes { body } } }
          }
        }
      }
    }'
  ```

If there are findings, triage every one before fixing anything:

1. Verify each finding against the code, the specs and the repository rules. Reproduce it where feasible (for example
   in a throwaway repo or with a failing test).
2. Tell the user, per finding, whether it is valid, a nitpick or rejected, with a one-line reason. Do not silently
   skip any.
3. Ask the user when you are unsure whether a finding is valid.
4. Fix only the valid findings (the Implement step of the workflow skill in use), run its Review step again, and push.
   If none is valid, skip this. Either way, tell the user and wait for their next review report.

Do not finalize or archive until the user approves.

## Finalize history

Squashes the fixups and rebases the branch on `origin/<default-branch>`. Sub-step 4 archives only for `implement-story` and
`implement-spec`, so those workflows archive here, while `write-spec`, bug fixes, chores and any repeat run find nothing
to archive.

1. Create a backup: `git branch -f backup/<branch>` (`-f` so a stale backup never blocks).
2. Squash the fixups: `GIT_SEQUENCE_EDITOR=: git rebase -i --autosquash $(git merge-base HEAD origin/<default-branch>)`.
   If it stops on a conflict, resolve it yourself and continue with `git rebase --continue`: the squash must not
   change the content, so the final content is the backup's, and the empty diff below proves the resolution. Then
   verify `git diff backup/<branch> HEAD` is empty. If it is not, run
   `git reset --hard backup/<branch>` and ask the user how to proceed. Keep the backup until the user decides;
   delete it if finalizing is abandoned.
3. Run `git fetch origin <default-branch>` and `git rebase origin/<default-branch>`. If it stops on conflicts, resolve them commit by commit
   and continue with `git rebase --continue`:
   - A conflict is non-trivial if it touches logic, behavior or specs, or if one side must win. This overrides the
     trivial examples below. Ask the user how to resolve it.
   - Otherwise it is trivial if it is a textual overlap where both sides' intent is clear and can be combined (for
     example adjacent edits, list or import ordering, lockfile regeneration). Resolve it yourself.
   - If you are unsure whether it is trivial, start a `general-purpose` subagent with model `claude-opus-5.5`. Give
     it the conflicted files, the commit being replayed, the change name (if any), and these two definitions. It either
     resolves the conflict, or makes no edits and reports it as non-trivial, in which case ask the user.

   If `<default-branch>` brought in changes, run all commands in the Commands section of `AGENTS.md` and tell the user. If there
   were conflicts, also run the Review step of the workflow skill in use, run the [commit check](#commit-check) (fixing
   failures as in sub-step 5), push with
   `git push --force-with-lease --force-if-includes`, tell the user, and wait for their re-approval before continuing.
4. Archive the change, depending on the workflow skill in use:
   - `implement-spec`: the change is the one named in the workflow, although it was added on `<default-branch>`. If
     `openspec/changes/<change-name>/` still exists on the branch, archive it. If not, skip only if
     `openspec/changes/archive/<date>-<change-name>/` (`<date>` is `YYYY-MM-DD`) exists on the branch: an earlier run
     archived it. If neither exists
     (for example, the change was removed on `<default-branch>`), tell the user and archive nothing.
   - `implement-story`: check for an unarchived change the branch adds:
     `git diff --name-only --diff-filter=A origin/<default-branch>...HEAD -- openspec/changes ':!openspec/changes/archive'`.
     If it lists files, archive the change they belong to. If it lists nothing during the Archive step, tell the user that
     no unarchived change was found on the branch.
   - `write-spec`, `fix-bug`, `do-chore` and `setup-repository`: never archive. Skip the archive, but still run the validation below.

   Archive with the `openspec-archive-change` skill on the feature branch and commit.
   Then run `openspec validate --all --strict`, also when nothing was archived (if the CLI is not installed, tell the user and wait for their decision).
   If it fails, run `git reset --hard backup/<branch>`, keep the backup, and tell the user with the output (🙋): the approved content must not change without a re-review. Then stop: do not run the commit check, push or delete the backup until the user decides.
   If it passes and the change was archived, update any path to it in the PR description: the archive moved it to `openspec/changes/archive/`.
5. Run the [commit check](#commit-check). If it fails, record the commit with `git rev-parse HEAD`, rewrite the
   history to fix every reported commit (for example with a non-interactive rebase that rewords it or adds the
   trailer), verify `git diff <recorded-commit> HEAD` is empty, and run the commit check again. Repeat until it
   passes. If a fix would change the content, run `git reset --hard <recorded-commit>` and ask the user how to
   proceed.
6. Push with `git push --force-with-lease --force-if-includes` and wait for `ci` with `gh pr checks <n> --watch`.
   If `ci` fails, fix it with fixup commits (the Implement step of the workflow skill in use), push them normally, and run this
   procedure again from sub-step 1.
7. Delete the backup only once `ci` is green: `git branch -D backup/<branch>`.

## Commit check

Verifies the commits mechanically, without a model, before a rewritten history is pushed:

```bash
.agents/skills/finish-work/scripts/check-commits.sh origin/<default-branch> [<issue>]
```

Pass the issue number of the Story or bug report on a `docs/`, `feature/` or `fix/` branch, so that every commit needs the
trailer `Refs: #<issue>`. Pass none on a `chore/` branch (including `setup-repository`),
which has no issue. It exits non-zero and names each offending commit by short SHA and subject when a commit is a
leftover `fixup!`, `squash!` or `amend!` commit, has a subject that is not a Conventional Commits subject or is longer
than 72 characters, or lacks the trailer. It exits `2` on a usage error, which is not a clean history. After changing
the script, run `.agents/skills/finish-work/scripts/check-commits.test.sh`.

## Archive

1. Wait for the user's explicit approval of the PR in the conversation. GitHub does not allow approving your own PR,
   so this is the approval.
2. Run [Finalize history](#finalize-history).

## Merge

1. Only when `ci` is green and the user has approved, merge the PR with a merge commit and delete the feature branch:
   `gh pr merge --merge --delete-branch`. Then run `git fetch --prune` to remove the stale remote-tracking branch.
   Then run `git rev-list --left-right --count <default-branch>...origin/<default-branch>`.
   - If the result is `0 0`, tell the user that local `<default-branch>` is up to date. Do not ask.
   - If the result is `0 N` with `N > 0`, `git symbolic-ref --short HEAD` prints `<default-branch>` in the current
     checkout and `git status --porcelain` is empty, run `git merge --ff-only origin/<default-branch>`, then tell the user that local `<default-branch>` was fast-forwarded by
     `N` commits.
   - Otherwise (ahead, diverged, other branch checked out, dirty tree, missing local branch or a failing command) do not
     touch `<default-branch>`: report what you found and ask the user.
   - Never use a merge commit, rebase or reset on `<default-branch>`.
   - In a worktree, skip this local update: [Clean up](#clean-up) does it from the main checkout.
2. If GitHub refuses because `<default-branch>` moved since the Archive or Finalize step, run [Finalize history](#finalize-history)
   (this includes the Commands section checks; handle `ci` failures as described there), and tell the user.
3. Never merge without the user's approval.
4. If the work ran in a worktree, clean it up as described in [Worktree](#worktree).

## Worktree

Used by the branch step of every workflow skill, and by Merge.

### Create the branch

1. Ask the user with the `ask_user` tool whether to run the workflow in a git worktree or in the current checkout, and
   run it where the user chose. Ask once. When resuming a branch, use the checkout where it is already checked out
   (`git worktree list` shows it).
2. Current checkout: create the branch from `origin/<default-branch>`.
3. Worktree: fetch `origin/<default-branch>`, then run
   `git worktree add --no-track -b <branch> ../<main-checkout-directory>-<branch-with-slashes-as-dashes> origin/<default-branch>`.
   - `--no-track` keeps the branch from tracking `origin/<default-branch>`.
   - Choosing a worktree is the permission for creating it outside the repository.

### Work in the worktree

- Run every command, file read and file edit, and every subagent (such as `reviewer`), in the worktree directory: use
  paths under it and name it in each subagent prompt.
- Never edit the main checkout.

### Clean up

After the PR is merged, run these from the main checkout, in this order:

1. The fast-forward step of [Merge](#merge).
2. Run `git -C <path> status --ignored --short`. `git worktree remove` deletes ignored files such as `.env`: if any
   exist, name them and ask the user before removing. Then run `git worktree remove <path>`. If it refuses, ask the
   user; never use `--force` on your own.
3. Delete the local branch. `git branch -d` refuses when `HEAD` of the main checkout does not contain the branch (for
   example when the fast-forward was skipped), so check instead:
   - If `git merge-base --is-ancestor <branch> origin/<default-branch>` succeeds, run `git branch -D <branch>`.
   - Otherwise ask the user and name the commits of the branch that are not on `origin/<default-branch>`.

Remove a worktree without a merged PR only when the user explicitly abandons the workflow. Never use `git branch -D` on
a branch that fails the check above without asking first.
