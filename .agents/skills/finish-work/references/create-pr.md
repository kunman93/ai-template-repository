# Create PR

Before creating the PR, clean up the history into atomic commits:

1. Create a backup: `git branch -f backup/<branch>` (`-f` so a stale backup never blocks).
2. Rewrite the history, for example by squashing fixups and rewording.
3. Verify the content is unchanged: `git diff backup/<branch> HEAD` must be empty.
   If it is not, run `git reset --hard backup/<branch>` and retry.
4. Run the [commit check](../SKILL.md#commit-check). If it fails, rewrite the history to fix every reported commit, repeat
   sub-step 3 against the same backup, and run the commit check again. Repeat until it passes. If a rewrite breaks the
   content, run `git reset --hard backup/<branch>`.
5. Have the custom `reviewer` subagent
   ([.github/agents/reviewer.agent.md](../../../../.github/agents/reviewer.agent.md)), pinned to Opus 5.5, do a commit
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

## After the first push

Do not rewrite the history during review. Fix CI failures and valid review findings with
`git commit --fixup=<sha>` commits targeting the commit they belong to, and push them normally, so the user can
review incremental changes. If a later commit also changed the same lines, target the latest of them (find it with
`git blame`), so the autosquash replays without conflicts. They are squashed in [Finalize history](finalize-history.md).
Never reword `fixup!` subjects (autosquash matches on them). A finding that is a new logical change, not belonging to an existing commit, gets a normal
atomic commit with the `git-commit` skill instead.

After every push, check the PR description against the branch. If a section is no longer accurate, update it with
`gh pr edit <n> --body-file -`, following the PR body rules of Create PR above.

## Wait for CI

Wait with `gh pr checks <n> --watch`. Right after a push it may report "no checks reported" before the run registers;
wait briefly and retry, it is not a failure. If `ci` fails, get the run id from `gh run list --branch <branch> --limit 1`
(or the link printed by `gh pr checks`), read the log with `gh run view <run-id> --log-failed`, return to the Implement step
of the workflow skill in use and fix it with fixup commits. Do the same after pushing fixes for review findings.
