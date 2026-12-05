---
name: use-worktree
description: 'Run a workflow in a git worktree or in the current checkout: choose, create, resume, work in and clean up the checkout of a workflow branch. The workflow skills (write-spec, implement-spec, fix-bug, do-chore, setup-repository) call it when they create or resume their branch; the user can name it to abandon a workflow that runs in a worktree.'
---

# Use a Worktree

The procedure that decides where a workflow runs: in a git worktree beside the main checkout, or in the current
checkout. Workflows start from the main checkout. The workflow skills link here instead of repeating it.

`<default-branch>` is the default branch named in `AGENTS.md`. For `setup-repository` it stands for `<gh-default>`, as in
`finish-work`. `<main-checkout>` is the path of the first entry of `git worktree list --porcelain`.

## Choose

Runs in the branch step of a workflow that starts new work. A continuation runs [Resume](#resume) instead.

1. Find `<main-checkout>`.
2. Preselect the worktree, and name the reason in the question, when either is true:
   - `git -C <main-checkout> symbolic-ref --short HEAD` is not `<default-branch>`.
   - `git -C <main-checkout> status --porcelain` is not empty.

   Otherwise preselect the current checkout.
3. Ask once with `ask_user`: a single choice between "worktree" and "current checkout". The preselected choice is the
   `default` of the field and is listed first. The message names the proposed worktree path (see [Create](#create)).
4. Later steps of the same workflow do not ask again. After a `/model` switch or a compacted context,
   `git worktree list` shows where the branch is.

Choosing the worktree is the permission to create, edit and remove it outside the repository (`AGENTS.md`).

## Create

The workflow's own checks for an existing branch run before Choose, unchanged.

- Current checkout: `git -C <main-checkout> switch --no-track -c <branch> origin/<default-branch>`.
- Worktree:
  1. The path is `<parent of main-checkout>/<main-checkout directory name>-<branch with "/" replaced by "-">`, for
     example `../ai-template-repository-docs-example-spec`. It is a sibling of the main checkout, never inside it.
  2. If the path exists, create nothing, tell the user and ask how to continue (for example for another path).
  3. Run `git -C <main-checkout> worktree add --no-track -b <branch> <path> origin/<default-branch>`.
  4. If git refuses (for example because the branch already exists), report git's message and ask.
  5. In worktree mode, follow [Work](#work) for every later step, including `finish-work` and every subagent prompt.

## Resume

Runs in the branch step instead of its existing-branch checks, Choose and Create, when the user asks to continue a
workflow whose branch exists. Starting a new workflow is not a continuation: its existing-branch checks apply.

1. Find the branch with `git worktree list --porcelain`. When its name is not certain, list the matching local
   branches and the worktrees that have them and ask the user; when none exists, tell the user.
2. Checked out in a worktree or in the main checkout: continue there and do not ask.
3. Not checked out anywhere: tell the user and run [Choose](#choose). Create then checks out the existing branch
   instead of a new one: `git -C <main-checkout> worktree add <path> <branch>` or `git -C <main-checkout> switch <branch>`.
4. A branch that exists only on `origin` is not fetched on your own: tell the user and ask.

## Work

In worktree mode, never edit the main checkout. It is only read (Choose) and written in [Clean up](#clean-up).

The routing below belongs to the branch the user chose a worktree for. A new Choose, for example the `write-spec`
restart under a new change name, replaces it: after a choice of the current checkout, run every command and edit in the
main checkout, not in an earlier worktree.

- Bash: start every command with `cd <path> &&`, or use `git -C <path>`. Each command runs in a fresh process in the
  main checkout, so the directory does not carry over.
- File tools: use absolute paths under the worktree.
- Subagents: name the worktree path in the prompt and say that every command and file read runs there.
- A fresh worktree has none of the ignored files of the main checkout (installed dependencies, `.env`). The Install
  command of the Commands section runs there. Copying `.env` is the user's call.

## Clean up

Runs after the Merge procedure of `finish-work` has merged the PR (from the worktree) and run `git fetch --prune`. Run
every command against the main checkout with `git -C <main-checkout>`.

1. Fast-forward the local default branch:
   - The main checkout is on `<default-branch>` and `git status --porcelain` is empty: when
     `git rev-list --left-right --count <default-branch>...origin/<default-branch>` prints `0 N` with `N > 0`, run
     `git merge --ff-only origin/<default-branch>`; with `0 0` there is nothing to do. Any other result is refused.
   - Otherwise, when the local `<default-branch>` exists: `git fetch origin <default-branch>:<default-branch>`. Git
     refuses a non-fast-forward.
   - Refused (including a dirty main checkout on `<default-branch>`), missing or failing: change nothing and keep going. Report it and ask after step 3.
2. `git worktree remove <path>`. If git refuses (for example because of uncommitted changes), report why and ask. Never
   use `--force` on your own.
3. If `git merge-base --is-ancestor <branch> origin/<default-branch>` succeeds, run `git branch -D <branch>` (not `-d`,
   which checks against the `HEAD` of the main checkout). Otherwise name the commits of
   `git log origin/<default-branch>..<branch>` and ask the user before deleting.

The order matters: git does not delete a branch that is checked out in a worktree.

## Abandon

Only on the user's explicit request to abandon a workflow that runs in a worktree. A paused workflow keeps its
worktree and branch.

1. Run step 2 of [Clean up](#clean-up).
2. Keep the branch, the remote branch and the PR. Give the user the command to delete the local branch
   (`git branch -D <branch>`); do not run it.
