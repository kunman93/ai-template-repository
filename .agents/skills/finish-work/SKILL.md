---
name: finish-work
description: 'Finish a Story, spec, bug fix or chore after its implementation is reviewed: clean up history and create the PR, wait for CI, read PR review findings, finalize history (autosquash and rebase on origin/<default-branch>), archive the OpenSpec change for implement-story and implement-spec, and merge. Use when it is time to push, open or update the PR, finalize, archive, or merge.'
---

# Finish a Story, Spec, Bug Fix or Chore

Procedures for the Create PR, Archive (`implement-story` and `implement-spec`) or Finalize (`write-spec`, bug fixes and chores), and Merge steps of the `implement-story`, `write-spec`, `implement-spec`, `fix-bug`, `do-chore` and `setup-repository` workflow skills. The approval gates stay in those skills. Every step runs on Sonnet 5.5 in the main session, except the commit review, which runs in the `reviewer` subagent pinned to Opus 5.5, so run the model and agent check of the workflow skill in use first. For `setup-repository`, "the Implement step" in the procedures means its step 3 (Branch and commit). For `write-spec`, "the Implement step" means a fixup commit on the change's files for a fix that does not change their meaning (anything else goes back to its steps 4 to 6), and "the Review step" means the reviewer-only pass that step 7 of `write-spec` describes.

## Procedures

Read only the file of the step you are on:

1. [Create PR](references/create-pr.md): clean up the history, push, create the PR and wait for `ci`.
2. [Read review findings](references/review-findings.md): triage the findings of the PR review. It also needs
   the [After the first push](references/create-pr.md#after-the-first-push) and
   [Wait for CI](references/create-pr.md#wait-for-ci) sections of Create PR.
3. [Archive](#archive) (`implement-story` and `implement-spec`) or [Finalize history](references/finalize-history.md)
   (`write-spec`, bug fixes and chores): squash the fixups, rebase, archive and wait for `ci`. It also needs the
   same two sections of Create PR.
4. [Merge](references/merge.md): merge the PR and update the local default branch.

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
2. Run [Finalize history](references/finalize-history.md).
