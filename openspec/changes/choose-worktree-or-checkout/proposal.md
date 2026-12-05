# Proposal

Story: #86

## Why

Every workflow creates its branch in the main checkout. A maintainer who works on several branches at once must stash
or commit before each workflow, and the agent can edit files the maintainer is working on. A git worktree keeps each
workflow's branch in its own directory. Today no workflow offers one, and the merge, the local fast-forward and the
branch deletion assume the main checkout.

## What Changes

- New skill `use-worktree` in `.agents/skills/use-worktree`. It holds the whole procedure once:
  - **Choose:** ask once with the `ask_user` tool whether to run the workflow in a git worktree or in the current
    checkout. Preselect the worktree, and say why, when the main checkout is on another branch than the default branch
    or has uncommitted changes. Otherwise preselect the current checkout.
  - **Create:** in a worktree, run `git worktree add --no-track` from `origin/<default-branch>`, in a sibling directory
    of the main checkout, without a separate permission prompt. In the current checkout, create the branch there as
    today.
  - **Resume:** when the user asks to continue a workflow, its branch is used where it is checked out, without
    asking.
  - **Work:** in worktree mode, run every command, file read, file edit and subagent in the worktree, and never edit the
    main checkout.
  - **Clean up:** after the merge, fast-forward the local default branch from the main checkout, remove the worktree
    (asking only when git refuses, never with `--force`), and delete the local branch only when it is merged into
    `origin/<default-branch>`. Otherwise ask.
  - **Abandon:** remove a worktree without a merged PR only when the user explicitly abandons the workflow. The branch
    is kept.
- The branch step of `write-spec`, `implement-spec`, `fix-bug` and `do-chore` creates or resumes its branch with
  `use-worktree`.
- `setup-repository` decides its changes in step 2 and writes them only after it has created its branch. It uses
  `use-worktree` only when it actually creates `chore/setup-repository`, and continues in the
  worktree where `chore/setup-repository` is already checked out, whatever the state of the main checkout.
- The Merge procedure of `finish-work` hands the local update to the Clean up of `use-worktree` when the work ran in a
  worktree.
- The `reviewer` agent runs its commands and reads its files in the worktree that the caller names.
- `AGENTS.md` points to `use-worktree`, states that choosing the worktree is the permission to create, edit and remove it
  outside the repository (no longer the only exception), and adds `git fetch origin <default-branch>:<default-branch>` to the fast-forward exception
  of the Git Workflow.

## Capabilities

### New Capabilities

- `workflow-worktree`: where a workflow runs (a git worktree or the current checkout), how a worktree is created,
  used, resumed and cleaned up, and where that procedure lives.

### Modified Capabilities

- `repository-setup`: `setup-repository` continues in the worktree where `chore/setup-repository` is already checked
  out, whatever the state of the main checkout, and creates `chore/setup-repository` with `use-worktree`.
- `default-branch`: `use-worktree` is one of the workflow skills that must not hard-code the default branch.
- `spec-writing`: `write-spec` creates its docs branch with `use-worktree`, and a continuation resumes the existing
  branch instead of asking for another name.
- `spec-implementation`: `implement-spec` creates its feature branch with `use-worktree`, and a continuation resumes
  the existing branch instead of asking what to do.

## Impact

- New: `.agents/skills/use-worktree/SKILL.md`.
- Changed: the `SKILL.md` of `write-spec`, `implement-spec`, `fix-bug`, `do-chore` and `setup-repository`;
  `.agents/skills/finish-work/references/merge.md`; `.github/agents/reviewer.agent.md`; `AGENTS.md`; `README.md`.
- At archive: `openspec/specs/workflow-worktree/spec.md` (new), and the specs `repository-setup`, `default-branch`,
  `spec-writing` and `spec-implementation`.
- Worktrees are sibling directories of the main checkout, outside the repository. A fresh worktree has none of the
  ignored files of the main checkout (for example installed dependencies or `.env`). The Install command of the
  Commands section runs there in the Verify clean state step.
- Out of scope: sessions started inside a worktree (`/worktree`), and stacking a branch on an unmerged parent (#28).
- Verification runs the workflows end to end in `kunman93/git-sandbox`.
