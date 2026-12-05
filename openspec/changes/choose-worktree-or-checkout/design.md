# Design

## Context

- Each workflow skill creates its branch in its step 1 (`setup-repository` in its step 3) with a one-line instruction:
  create the branch from `origin/<default-branch>`. Everything after that runs in the session's working directory,
  the main checkout.
- The Merge procedure of `finish-work` (`references/merge.md`) runs `gh pr merge --merge --delete-branch`, then
  fast-forwards the local default branch with `git merge --ff-only` only when the current checkout is on it and clean.
  `AGENTS.md` allows only that one change to the default branch.
- The `reviewer` agent runs `git diff origin/<default-branch>...HEAD` and similar commands in its own working
  directory, which is the main checkout.
- PR #85 tried this as a chore with a Worktree section in `finish-work`. The Story moves it into a change and asks for
  one skill. The Story's sandbox checks:
  - `gh pr merge --merge --delete-branch` run in a worktree merges, deletes the remote branch, skips the local delete
    and exits 0.
  - `git fetch origin <default-branch>:<default-branch>` fast-forwards a local default branch that is not checked out.
    It refuses when the branch is checked out or the update is not a fast-forward.
  - A session in the main checkout can create and edit a sibling worktree without a permission prompt.

## Goals / Non-Goals

**Goals:**

- A workflow can run beside other work without touching the main checkout.
- The procedure is written once and every workflow uses it the same way.
- Nothing the maintainer has not merged or explicitly abandoned is deleted.

**Non-Goals:**

- Sessions started inside a worktree (`/worktree`). Workflows start from the main checkout.
- Stacking a branch on an unmerged parent (#28).
- Copying ignored files (for example `.env`) into a new worktree.
- Changing the Merge procedure when the work ran in the current checkout.

## Decisions

### A new skill `use-worktree`

- One file, `.agents/skills/use-worktree/SKILL.md`, with the sections Choose, Create, Resume, Work, Clean up and
  Abandon.
- Its description says that the workflow skills call it when they create their branch, and that the user can name it
  to abandon a workflow in a worktree. This keeps it from being picked for other requests.
- Alternative: a reference file in `finish-work`, as in PR #85. Rejected by the user: branch creation does not belong
  in a skill named "finish".
- `<default-branch>` keeps its meaning from `AGENTS.md`. For `setup-repository` it stands for `<gh-default>`, like in
  `finish-work`.

### Choose

Runs in the branch step of a workflow that starts new work. A continuation runs Resume instead.

1. Find the main checkout: the first entry of `git worktree list --porcelain`.
2. Preselect the worktree when `git -C <main-checkout> symbolic-ref --short HEAD` is not `<default-branch>` or
   `git -C <main-checkout> status --porcelain` is not empty, and name the reason in the question. Otherwise preselect
   the current checkout.
3. Ask once with `ask_user`: a single choice between "worktree" and "current checkout". The preselected choice is the
   field's `default` and is listed first. The message names the proposed worktree path.
4. Later steps of the same workflow do not ask again. After a `/model` switch or a compacted context,
   `git worktree list` shows where the branch is.

### Create

- Current checkout: `git switch --no-track -c <branch> origin/<default-branch>`, as the workflows do today.
- Worktree:
  - Path: `<parent of main-checkout>/<main-checkout directory name>-<branch with "/" replaced by "-">`, for example
    `../ai-template-repository-docs-example-spec`. It is a sibling of the main checkout, never inside it.
  - If the path exists, create nothing, tell the user and ask (for example for another path).
  - `git -C <main-checkout> worktree add --no-track -b <branch> <path> origin/<default-branch>`.
  - If git refuses (for example because the branch already exists), report git's message and ask.
- The workflows' own checks for an existing branch run before Choose, unchanged.

### Resume

- When the user asks to continue a workflow whose branch exists, the workflow's branch step runs Resume instead of its
  existing-branch checks, Choose and Create. `write-spec` does not derive the change name again, because it can differ
  from the one in use (for example after "Name already taken"). It finds the branch among the local `docs/*-spec`
  branches that add a proposal with the line `Story: #<n>`, and asks when there is none or more than one. Only the
  proposals the branch adds count (`git diff --name-only origin/<default-branch>...<branch> --
  'openspec/changes/*/proposal.md'`), because every branch also contains the proposals already merged.
- The `spec-writing` and `spec-implementation` specs get the same exemption, so their "branch already exists" rules
  apply only to new work.
- If `git worktree list --porcelain` shows the branch checked out (in a worktree or the main checkout), continue there
  and do not ask.
- If it is not checked out anywhere, tell the user and run Choose. Create then checks out the existing branch instead
  of a new one: `git -C <main-checkout> worktree add <path> <branch>` or `git switch <branch>`. A branch that exists
  only on `origin` is not fetched on the agent's own: the agent tells the user and asks.
- Starting a new workflow is not a continuation: its existing-branch checks apply as before.
- A `write-spec` restart under a new change name (its step 5) is a new branch creation and runs Choose again. The
  agent names the old worktree next to the old branch when it asks the user what to do with them.

### Work

- Bash: start every command with `cd <path> &&`, or use `git -C <path>`. Each command runs in a fresh process in the
  main checkout, so the directory does not carry over.
- File tools: use absolute paths under the worktree.
- Subagents: name the worktree path in the prompt and say that every command and file read runs there. The
  `reviewer` agent file gets a rule to run its commands and read its files in the worktree the caller names.
- `AGENTS.md`: choosing the worktree is the permission to create, edit and remove it outside the repository. The
  line that calls the OpenSpec install "the one exception" and the line that points branch deletion only to the Merge
  procedure of `finish-work` are updated to match.
- The main checkout is only read (Choose) and written in Clean up.

### Clean up

Runs after the Merge procedure of `finish-work` has merged the PR (from the worktree) and run `git fetch --prune`. All
commands run against the main checkout with `git -C <main-checkout>`:

1. Fast-forward the local default branch:
   - The main checkout is on `<default-branch>`: the existing rules of Merge step 1 (`git merge --ff-only` only when
     the checkout is clean and only behind).
   - Otherwise, when the local `<default-branch>` exists: `git fetch origin <default-branch>:<default-branch>`. Git
     itself refuses a non-fast-forward.
   - Refused, missing or failing: change nothing and keep going. Report it and ask after step 3, because steps 2 and 3
     do not depend on it.
2. `git worktree remove <path>`. If git refuses, report why and ask. Never `--force` on its own.
3. If `git merge-base --is-ancestor <branch> origin/<default-branch>` succeeds, `git branch -D <branch>`. `-D` with this
   check, because `-d` checks against `HEAD` of the main checkout, which can be another branch. Otherwise name the
   commits of `git log origin/<default-branch>..<branch>` and ask the user. The PR is merged at this point, so
   deleting after the user agrees is in line with "Delete a feature branch only after its PR has been merged" in
   `AGENTS.md`.

The order matters: git does not delete a branch that is checked out in a worktree.

`merge.md` step 1 says: in a worktree, skip the local update and run Clean up of `use-worktree`. `AGENTS.md` adds
`git fetch origin <default-branch>:<default-branch>` to the fast-forward exception of the Git Workflow.

### No check of ignored files before removal

- PR #85 listed ignored files (such as `.env`) and asked before removal. The Story asks only when git refuses.
- Ignored files in a fresh worktree are made by the workflow itself (installed dependencies, build output), so losing
  them costs nothing. Follow the Story.

### Abandon

- Only on the user's explicit request: run step 2 of Clean up. The branch, the remote branch and the PR are kept; the
  agent gives the user the command to delete the local branch. Its PR is not merged, so `AGENTS.md` does not allow the
  agent to delete it, and `write-spec` and `implement-spec` say "Do not delete branches … yourself".

### setup-repository

- Step 1: before the uncommitted-changes check, look for `chore/setup-repository` in `git worktree list`, in a worktree
  other than the main checkout. If it is there, continue in that worktree whatever the branch, position or
  uncommitted changes of the main checkout. The uncommitted-changes check, the reads and every later step up to the Merge run
  in that worktree, and step 1.2 counts it as "On `chore/setup-repository`".
- Step 2 only decides. Today it applies each confirmed change (including `gh skill install`) to the working tree
  right away, and `git switch -c` in step 3 carries the edits along. A new worktree from `origin/<gh-default>` would
  not have them. So step 2 records the confirmed changes and writes nothing, and runs no command either: an Install
  or Build command can create files such as `package-lock.json`. Step 3 creates the branch first and then, in the
  chosen checkout, runs each confirmed command once (showing any failure before writing it) and applies every
  confirmed change.
- Step 3 derives the `ci` steps only from the commands still confirmed after the trial run, so a dropped command
  leaves no `ci` step behind.
- Only confirmed commands and stack skill installs run in step 3 and can fail there, so only they can be dropped. The
  default-branch change (the `AGENTS.md` Repository section and both `ci.yml` filters) has no trial run and stays one
  change, so step 2's ruleset decision still holds in step 3.
- When the user drops changes in step 3 and nothing is left to commit, the agent asks whether to abandon the branch.
  It deletes nothing on its own, because the branch has no merged PR (Story AC8, `AGENTS.md`).
  - Yes: this is the explicit abandon. In a worktree, run Abandon (remove the worktree, keep the branch, give the
    delete command). In the current checkout, switch back to `<gh-default>`, keep the branch and give the delete
    command. If git refuses because of files a command created, report them and ask.
  - No: keep the branch and its checkout, and report where they are.
  - Either way, step 7 still creates a confirmed ruleset (there is no PR, so it runs right away), because the ruleset
    does not depend on the branch.
- Step 3 creates `chore/setup-repository` with `use-worktree`. It runs only when a change was confirmed, so a run with
  nothing to change asks nothing.
- Steps 7 (Ruleset) and 8 (Final report) run after Merge, whose Clean up has removed the worktree. They run from the
  main checkout. Step 7 needs no file: it only calls `gh api`, and its condition was decided in step 2.
- With step 2 writing nothing, the main checkout reaches step 3 on `<gh-default>`, clean and at the tip of `origin`,
  so the question there always preselects the current checkout.

## Risks / Trade-offs

- [The agent runs a command without `cd <path>` and edits the main checkout] -> The Work section names the rule for
  bash, file tools and subagents. The sandbox verification checks that `git status` of the main checkout is unchanged
  after a full workflow in a worktree.
- [A fresh worktree lacks installed dependencies and `.env`] -> The Verify clean state step runs the Install command
  there. Copying `.env` stays the user's call.
- [Ignored files are deleted with the worktree] -> Accepted; see "No check of ignored files before removal".
- [The worktree outlives a paused workflow] -> Intended: it stays until the merge or an explicit abandon, and
  `git worktree list` shows it.
