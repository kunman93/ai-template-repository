# Finalize history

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
   were conflicts, also run the Review step of the workflow skill in use, run the [commit check](../SKILL.md#commit-check) (fixing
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
5. Run the [commit check](../SKILL.md#commit-check). If it fails, record the commit with `git rev-parse HEAD`, rewrite the
   history to fix every reported commit (for example with a non-interactive rebase that rewords it or adds the
   trailer), verify `git diff <recorded-commit> HEAD` is empty, and run the commit check again. Repeat until it
   passes. If a fix would change the content, run `git reset --hard <recorded-commit>` and ask the user how to
   proceed.
6. Push with `git push --force-with-lease --force-if-includes` and wait for `ci` with `gh pr checks <n> --watch`.
   Right after a push it may report "no checks reported"; see [Wait for CI](create-pr.md#wait-for-ci). If `ci` fails,
   fix it with fixup commits as [After the first push](create-pr.md#after-the-first-push) describes (the Implement step of the
   workflow skill in use), push them normally, and run this procedure again from sub-step 1.
7. Delete the backup only once `ci` is green: `git branch -D backup/<branch>`.
