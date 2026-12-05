# workflow-worktree Specification

## Purpose

Lets the maintainer run each workflow that creates a branch either in a git worktree or in the current checkout, so
parallel work stays out of the main checkout, and defines how a worktree is created, used, resumed and cleaned up.

## Requirements

### Requirement: A workflow asks where to run when it creates its branch
When `write-spec`, `implement-spec`, `fix-bug`, `do-chore` or `setup-repository` creates its branch, the agent SHALL
ask the user once, with the `ask_user` tool, whether to run the workflow in a git worktree or in the current checkout,
and SHALL run the rest of the workflow where the user chose.

#### Scenario: User chooses the current checkout
- **WHEN** a workflow creates its branch and the user chooses the current checkout
- **THEN** the agent creates the branch from `origin/<default-branch>` in the main checkout and runs the workflow there

#### Scenario: User chooses a worktree
- **WHEN** a workflow creates its branch and the user chooses a worktree
- **THEN** the agent creates the branch in a new worktree and runs the rest of the workflow there

#### Scenario: Asked only once
- **WHEN** a workflow has asked where to run and continues with a later step, including after a `/model` switch
- **THEN** the agent does not ask again and keeps running where the user chose

#### Scenario: Restart under a new branch
- **WHEN** `write-spec` restarts under a new change name after a changed Story
- **THEN** it asks again where to run the new branch, and names the old worktree when it asks the user what to do with
  the old branch

### Requirement: The question preselects the safer choice
The question SHALL preselect the worktree, and say why, when the main checkout is on a branch other than the default
branch or has uncommitted changes. Otherwise it SHALL preselect the current checkout. The preselected choice is the
default of the question and is listed first.

#### Scenario: Main checkout on another branch
- **WHEN** a workflow creates its branch and the main checkout is on `feature/other`
- **THEN** the question preselects the worktree and says that the main checkout is on `feature/other`

#### Scenario: Main checkout has uncommitted changes
- **WHEN** a workflow creates its branch and the main checkout is on the default branch with uncommitted changes
- **THEN** the question preselects the worktree and says that the main checkout has uncommitted changes

#### Scenario: Clean main checkout on the default branch
- **WHEN** a workflow creates its branch and the main checkout is on the default branch without uncommitted changes
- **THEN** the question preselects the current checkout

### Requirement: A worktree is created from the default branch next to the main checkout
In worktree mode, the agent SHALL create the branch with `git worktree add --no-track` from `origin/<default-branch>`,
in a sibling directory of the main checkout, without a separate permission prompt. It SHALL NOT reuse or overwrite an
existing directory.

#### Scenario: Worktree created
- **WHEN** the user chooses a worktree for the branch `docs/example-spec`
- **THEN** the branch is created from `origin/<default-branch>` in a new sibling directory of the main checkout, does
  not track `origin/<default-branch>`, and the agent does not ask for permission again

#### Scenario: Directory already exists
- **WHEN** the user chooses a worktree and its directory already exists
- **THEN** the agent creates no branch and no worktree, tells the user and asks how to continue

#### Scenario: Git refuses to create the worktree
- **WHEN** `git worktree add` fails, for example because the branch already exists
- **THEN** the agent reports git's message and asks the user how to continue

### Requirement: Worktree mode keeps the main checkout untouched
In worktree mode, every command, file read, file edit and subagent of the workflow SHALL run in the worktree. The
agent SHALL NOT edit the main checkout, except for the cleanup after the merge.

#### Scenario: Commands and edits
- **WHEN** a workflow runs in a worktree and runs a command, reads a file or edits a file
- **THEN** it does so in the worktree, and `git status` of the main checkout is unchanged

#### Scenario: Reviewer subagent
- **WHEN** a workflow in a worktree has the `reviewer` subagent review the branch
- **THEN** the reviewer runs its commands and reads its files in the worktree and reviews the branch checked out there

### Requirement: A resumed branch stays where it is checked out
When the user asks to continue a workflow whose branch is already checked out, the agent SHALL find the branch with
`git worktree list` and continue where it is checked out, in the main checkout or in a worktree. It SHALL skip the
workflow's checks for an existing branch and SHALL NOT ask where to run.

#### Scenario: Resume a branch checked out in a worktree
- **WHEN** a new session in the main checkout is asked to continue the bug fix on `fix/example`, and
  `git worktree list` shows that branch checked out in a worktree
- **THEN** the agent continues in that worktree without asking

#### Scenario: Resume a branch checked out in the main checkout
- **WHEN** the user asks to continue the workflow on `fix/example` and it is checked out in the main checkout
- **THEN** the agent continues in the main checkout without asking

#### Scenario: Branch exists but is not checked out
- **WHEN** the user asks to continue the workflow on `fix/example` and `git worktree list` does not show it checked out
- **THEN** the agent tells the user, asks where to run, and checks out the existing branch there instead of creating
  a new one

#### Scenario: New workflow on an existing branch name
- **WHEN** the user starts a new workflow, not a continuation, and its branch already exists
- **THEN** the workflow's own checks for an existing branch apply, as before

### Requirement: The local default branch is fast-forwarded from the main checkout after a merge
After the PR of a worktree branch is merged, the agent SHALL update the local default branch from the main checkout
only by fast-forward: with `git merge --ff-only` when the default branch is checked out there without uncommitted
changes, otherwise with `git fetch origin <default-branch>:<default-branch>`. When the update is refused or not
possible, it SHALL report it and ask the user.

#### Scenario: Default branch checked out in the main checkout
- **WHEN** a worktree PR is merged and the main checkout is on the default branch without uncommitted changes
- **THEN** the agent fast-forwards it with `git merge --ff-only origin/<default-branch>`

#### Scenario: Main checkout on another branch
- **WHEN** a worktree PR is merged and the main checkout is on `feature/other`
- **THEN** the agent fast-forwards the local default branch with `git fetch origin <default-branch>:<default-branch>`
  and leaves `feature/other` and its files unchanged

#### Scenario: Default branch checked out with uncommitted changes
- **WHEN** a worktree PR is merged and the main checkout is on the default branch with uncommitted changes
- **THEN** the agent does not update the default branch, reports the uncommitted changes and asks the user

#### Scenario: Update refused
- **WHEN** the local default branch cannot be fast-forwarded, for example because it has local commits
- **THEN** the agent leaves it unchanged, still removes the worktree and the merged branch, then reports what it found
  and asks the user

### Requirement: The worktree and its branch are removed after the merge
After the PR is merged, the agent SHALL remove the worktree and SHALL delete the local branch only when it is merged
into `origin/<default-branch>`. Otherwise it SHALL ask the user. It SHALL never use `--force` on its own.

#### Scenario: Clean removal
- **WHEN** a worktree PR is merged and the worktree has no uncommitted changes
- **THEN** the agent removes the worktree without asking, and deletes the local branch because it is merged into
  `origin/<default-branch>`

#### Scenario: Git refuses to remove the worktree
- **WHEN** `git worktree remove` refuses, for example because of uncommitted changes
- **THEN** the agent does not force it, tells the user why and asks

#### Scenario: Branch not merged
- **WHEN** the local branch has commits that are not on `origin/<default-branch>`
- **THEN** the agent does not delete the branch on its own, names those commits and asks the user

### Requirement: A worktree without a merged PR is removed only when the user abandons the workflow
The agent SHALL remove a worktree whose PR is not merged only when the user explicitly abandons the workflow. It SHALL
then remove only the worktree, with the same rules as after a merge, and keep the branch.

#### Scenario: Workflow paused
- **WHEN** a workflow in a worktree stops before its PR is merged, and the user has not abandoned it
- **THEN** the worktree and its branch stay

#### Scenario: Workflow abandoned
- **WHEN** the user explicitly abandons a workflow that runs in a worktree
- **THEN** the agent removes the worktree, asking when git refuses, keeps the branch and gives the user the command to
  delete it

### Requirement: The procedure lives in one skill
The procedure SHALL live in the skill `use-worktree` in `.agents/skills/use-worktree`. The five workflow skills and the
Merge procedure of `finish-work` SHALL link to it instead of repeating it, and `AGENTS.md` SHALL point to it.

#### Scenario: Workflow skills link to the procedure
- **WHEN** a maintainer reads the branch step of `write-spec`, `implement-spec`, `fix-bug`, `do-chore` or
  `setup-repository`
- **THEN** it links to `use-worktree` and does not repeat the procedure

#### Scenario: AGENTS.md points to the skill
- **WHEN** a maintainer reads the Implementation Workflow section of `AGENTS.md`
- **THEN** it says that every workflow creates its branch with `use-worktree`

### Requirement: Choosing the worktree is the permission to work outside the repository
`AGENTS.md` SHALL state that the user's choice of a worktree is the permission to create, edit and remove the worktree
outside the repository, as an exception to asking before modifying anything outside the repository.

#### Scenario: No extra permission prompt
- **WHEN** the user has chosen a worktree
- **THEN** the agent creates, edits and, under the cleanup rules, removes the sibling directory without asking for
  permission again, and `AGENTS.md` states this exception
