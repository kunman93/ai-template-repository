# Tasks

## 1. The use-worktree skill

- [x] 1.1 Create `.agents/skills/use-worktree/SKILL.md` with front matter (`name: use-worktree` and a description
  that says the workflow skills call it when they create or resume their branch, and that the user can name it to
  abandon a workflow in a worktree). Write the sections Choose, Create, Resume, Work, Clean up and Abandon as
  design.md describes, with `<default-branch>` for the default branch and `<main-checkout>` for the main checkout's
  path. In Choose, state that the preselected choice is the `default` of the `ask_user` field and is listed first.
  Verify by reading that each requirement of the `workflow-worktree` delta spec is covered by exactly one section,
  except "The procedure lives in one skill" and "Choosing the worktree is the permission…", which tasks 2 and 3
  cover, and that `main` does not appear as a branch name.

## 2. Workflow skills

- [x] 2.1 In the branch step of `write-spec`, `implement-spec`, `fix-bug` and `do-chore`:
  - Start with: when the user asks to continue the workflow on its existing branch, run Resume of `use-worktree`
    (a link to `../use-worktree/SKILL.md`) instead of the rest of the step. In `write-spec`, find the branch by the
    `Story: #<n>` line of the `proposal.md` that a local `docs/*-spec` branch adds, as design.md describes.
  - In `write-spec` step 5 (Story changed): the restart under a new name runs Choose again, and the question about the
    old docs branch names its worktree too.
  - Keep each skill's existing checks for a new branch, then create the branch with Choose and Create of
    `use-worktree`.
  - Verify that none of them repeats the procedure.
- [x] 2.2 In `setup-repository` step 1, before the uncommitted-changes check: when `git worktree list` shows
  `chore/setup-repository` in a worktree other than the main checkout, continue in that worktree whatever the state of
  the main checkout, and run the uncommitted-changes check, the reads and every later step up to the Merge there. In step 2, record
  each confirmed change, write nothing and run no command (including `gh skill install` and the trial run of a
  command). In step 3, create `chore/setup-repository` with `use-worktree` first; then, in the chosen checkout, run
  each confirmed command once, apply every confirmed change, derive the `ci` steps only from the commands still
  confirmed, let only a failed command or skill install be dropped (never the default-branch change), and
  commit. When nothing is left to commit, ask whether to abandon, as design.md describes. Say that steps 7 and 8 run from the main checkout once Merge has removed the worktree. Verify by reading
  the scenarios of the `repository-setup` delta spec against steps 1 to 3.
- [x] 2.3 In `.agents/skills/finish-work/references/merge.md` step 1: when the work ran in a worktree, run
  `gh pr merge` and `git fetch --prune` from the worktree, then skip the local update and run Clean up of
  `use-worktree`. Verify that the current-checkout path of step 1 is unchanged.

## 3. Reviewer, AGENTS.md and README.md

- [x] 3.1 In `.github/agents/reviewer.agent.md`, add a rule: when the caller names a worktree, run every command
  (`cd <path> &&` or `git -C <path>`) and read every file in it. Verify that the allowed-commands rule still holds.
- [x] 3.2 In `AGENTS.md`:
  - Implementation Workflow: every workflow creates or resumes its branch with `use-worktree`.
  - Working Style: choosing a worktree is the permission to create, edit and remove it outside the repository.
  - Implementation Workflow, OpenSpec sync: replace "the one exception to the rule above" so that it no longer claims
    to be the only exception.
  - Git Workflow: add `git fetch origin <default-branch>:<default-branch>` to the fast-forward exception, naming the
    Clean up of `use-worktree`. In "Delete a feature branch only after its PR has been merged", point to the Clean up
    of `use-worktree` next to the Merge procedure of `finish-work`.
  - Verify that `AGENTS.md` names `main` as a branch only as the default branch value of the Repository section.
- [x] 3.3 In `README.md`, list `use-worktree` under `.agents/skills/` with a one-line description that says a workflow
  can run in a sibling directory of the checkout.

## 4. Verification

- [x] 4.1 Run `openspec validate --specs --strict` and `openspec validate choose-worktree-or-checkout --strict`.
- [ ] 4.2 In `kunman93/git-sandbox`, with this branch's skills copied in, run `do-chore` end to end twice:
  - Worktree mode with the main checkout on another branch with uncommitted changes. Check:
    - the preselection and its reason;
    - that the reviewer's report names the worktree branch and its commits;
    - that `git status` of the main checkout is unchanged at the end;
    - that the local default branch was fast-forwarded with `git fetch origin <default-branch>:<default-branch>`;
    - that the worktree and the local branch are gone.
  - Current-checkout mode from a clean default branch. Check the preselection and that the Merge behaves as before.
- [ ] 4.3 In the sandbox:
  - Continue a branch checked out in a worktree from a new session. Check that it asks nothing and works in that
    worktree.
  - Abandon a workflow in a worktree. Check that the worktree is removed, the branch is kept and the delete command
    is given.
  - Merge a worktree PR whose local branch has a commit that is not on `origin/<default-branch>`. Check that the agent
    names the commit and asks before deleting the branch.
  - Start each `setup-repository` run below from this sandbox state: the default branch is already set and `ci.yml`
    triggers on it; no `chore/setup-repository` branch, worktree, PR or `ci` ruleset exists; and every change the
    run does not name is declined or already set. Restore it before each run.
  - Run `setup-repository` with a confirmed stack skill and choose a worktree. Check that the skill is installed in
    the worktree and the main checkout is unchanged.
  - Run `setup-repository`, confirm one command that fails its trial run and a ruleset, choose a worktree and drop
    the command in step 3. Check:
    - that the agent asks whether to abandon and, on yes, removes the worktree, keeps the branch and gives the
      delete command;
    - that no command after the abandon targets the removed worktree path and steps 4 to 6 are skipped;
    - that the ruleset is still created and step 8 reports from the main checkout.
  - Repeat that run, answering no. Check that the branch and its worktree are kept, the agent reports where they
    are, and the ruleset is still created.
  - Run `setup-repository` with a confirmed stack skill and a confirmed ruleset, choose a worktree and merge the
    Setup PR. Check that the worktree is removed and the ruleset is still created.
