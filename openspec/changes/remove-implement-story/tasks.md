# Tasks

## 1. Remove the skill and route every Story to the two workflows

- [ ] 1.1 Delete `.agents/skills/implement-story/`. Verify `ls .agents/skills` no longer lists it.
- [ ] 1.2 In `AGENTS.md` (Implementation Workflow), make these edits:
  - Remove the `implement-story` bullet.
  - Let "The spec of a Story" bullet and "Any other request to work on a Story" cover every Story request, including
    one for spec and code in one PR.
  - Verify `grep -n implement-story AGENTS.md` prints nothing.
- [ ] 1.3 In `README.md`, make these edits:
  - Drop `implement-story` and its single-PR sentence from the Story skills entry and from the `finish-work` entry.
  - Drop "(or `implement-story` ...)" from the closing workflow sentence.
  - Verify `grep -n implement-story README.md` prints nothing.

## 2. Finish-work

- [ ] 2.1 In `.agents/skills/finish-work/SKILL.md`, make these edits:
  - Remove `implement-story` from the description, the intro sentence and the Archive entry of the procedure list.
  - Keep `implement-spec` named for archiving.
- [ ] 2.2 In `references/create-pr.md`, change the Story bullet to name only `implement-spec`.
- [ ] 2.3 In `references/finalize-history.md`, make these edits:
  - Remove `implement-story` from the intro.
  - Remove the `implement-story` bullet of sub-step 4 (the `git diff --diff-filter=A` lookup).
  - Keep the `implement-spec` bullet and the never-archive bullet unchanged.
  - Verify `grep -rn implement-story .agents/skills/finish-work` prints nothing.

## 3. Reviewer and implement-spec revision review

- [ ] 3.1 In `.github/agents/reviewer.agent.md`, extend the Spec review section and the description:
  - Name the two branches the mode runs on:
    - the `docs/` branch of `write-spec`, in its Review plan step and on later passes once its PR exists
    - the `feature/` branch of `implement-spec` after a revision of the change
  - For an `implement-spec` branch, the caller names the change, the Story and the baseline commit of the revision.
    The reviewer reads the revision with `git diff <baseline>..HEAD -- openspec/changes/<change-name>/` and skips the
    Scope check.
  - On that branch, a ticked task is a finding only when the revision changed its text (MAJOR). A task changed by an
    earlier, approved revision is not part of the diff.
  - Keep those two checks for the `docs/` branch of `write-spec`, named by its workflow, not by its content.
  - Verify `grep -n implement-story .github/agents/reviewer.agent.md` prints nothing.
- [ ] 3.2 In `.agents/skills/implement-spec/SKILL.md`, in the "Otherwise" list of step 3:
  - As the first sub-step, before "Revise the artifacts", record `HEAD` as the baseline of the revision. Keep it until
    the user approves the revision, through every review retry and every return to "Otherwise" (for example after the
    user calls the Story incomplete). Record a new baseline only for a revision after that approval.
  - Insert a step after "Commit the revised artifacts":
    - Have the custom `reviewer` subagent do a spec review of the revision. Name the change, the Story and the
      baseline.
    - On any CRITICAL or MAJOR finding, revise again with `openspec-update-change`, commit, and review again until
      the verdict is APPROVE.
    - A finding that shows the Story itself is wrong goes to the "If the Story itself is wrong" branch of step 3.
  - Replace "Ask the user to review the revision" with: ask the user to review the revision, naming the remaining
    MINOR findings, and wait for their explicit approval. Ask only after the reviewer's APPROVE, not after each
    review retry. If the user asks for changes, return to "Revise the artifacts" and keep the baseline.
  - Also update the intro sentence that lists which steps run the `reviewer` subagent.
  - Verify by reading that the "Story incomplete" path (which follows "Otherwise") reaches the review.

- [ ] 3.3 In `.agents/skills/write-spec/SKILL.md`, step 5, add a bullet for a finding that shows the Story itself is
  wrong:
  - Stop revising and tell the user whether you think the Story is incomplete or changed, with a one-sentence reason
    (propose changed when unsure). Wait for the user's decision. Ask the user to correct the Story issue and wait
    until they confirm.
  - Incomplete: revise the change with `openspec-update-change`, commit, and run the review again.
  - Changed: ask the user what to do with the docs branch, its PR if one exists, and the change, and restart at step 1
    under a new, unused change name. Delete no branch and open no PR for the old docs branch
    yourself.
  - Verify by reading that step 5 no longer loops on a finding against the Story.

## 4. Verification in git-sandbox

Runs from the main session after groups 1 to 3, in a clone of `kunman93/git-sandbox` (default branch `master`) in the
session workspace. Ask the maintainer for permission to change `kunman93/git-sandbox` first. Record
`git ls-remote origin master` before starting.

Setup:

- Push a throwaway base branch `sandbox/remove-implement-story-base`, cut from `origin/master`, that holds the files of
  this feature branch.
- In both scenarios, treat that branch as `<default-branch>`, and tell the custom `reviewer` subagent the same.
- If a reviewer report does not follow the revised spec review mode, the session loaded the old agent file. Stop and
  ask the user to restart the session on the feature branch.

- [ ] 4.1 Scenario A, a revision in `implement-spec`:
  - Seed the base branch with a Story issue (created with `write-story`) and a merged change for it with tasks 1.1 to
    1.4. In that change, a spec scenario and task 1.3 disagree on the output.
  - Run `implement-spec` on it. Implement and tick tasks 1.1 and 1.2, then hit the disagreement in task 1.3.
  - Revise the change so that the revision also rewrites the text of ticked task 1.1, leaves it ticked, and adds one
    vague phrase that still has only one reading (a planted MINOR).
  - Verify that the reviewer runs before the user is asked to approve, and reports the rewritten ticked task 1.1 as
    MAJOR.
  - Verify that it does not report the code files or ticked task 1.2, whose text is unchanged.
  - Verify that the reviewer reports the planted phrase as MINOR.
  - Verify that after a fix (untick task 1.1) the reviewer approves, and only then the user is asked to approve,
    naming the MINOR findings of the reviewer's last APPROVE report. If the loop also removed the planted phrase,
    record that, plant it again and repeat the review.
  - Approve the revision, then implement and tick tasks 1.1 and 1.3. Task 1.1 is now ticked and its text differs from
    the base branch.
  - Make a second revision that changes only the text of unticked task 1.4.
  - Verify that the reviewer is called with a new baseline, not the first revision's, and reports neither task 1.1 nor
    task 1.2.
- [ ] 4.2 Scenario B, a finding against the Story in `write-spec`:
  - Create a Story issue with `write-story` whose two acceptance criteria contradict each other.
  - Run `write-spec`. In step 4, plant the defect: the change follows both criteria and does not resolve the
    contradiction.
  - If the skill raises the contradiction before step 5, record that, then rerun steps 4 and 5 with the planted plan.
  - Verify that the reviewer reports the contradiction as a finding against the Story, and that the skill stops
    revising and asks the user whether the Story is incomplete or changed.
  - Verify that no revision commit follows the finding until the user answers.
- [ ] 4.3 Close the sandbox issues and any PR, and delete the throwaway branches (remote and local). Then, from the
  clone, verify `git ls-remote origin master` shows the same commit as before and record it. Only then delete the
  clone.

## 5. Living specs and final checks

- [ ] 5.1 Confirm that the delta specs of this change cover `spec-writing`, `spec-implementation`, `pull-requests` and
  `default-branch`. Verify `openspec validate remove-implement-story --strict` passes.
- [ ] 5.2 Verify that no file outside the archive, this change and the living specs names the skill. The living specs
  change when the change is archived, so do not edit them by hand:
  `git grep -n implement-story -- ':!openspec/changes/archive' ':!openspec/changes/remove-implement-story' ':!openspec/specs'`
  prints nothing.
- [ ] 5.3 Verify that the archive is unchanged: `git diff --stat origin/<default-branch>...HEAD -- openspec/changes/archive` prints
  nothing.
- [ ] 5.4 Run all commands in the Commands section of `AGENTS.md`, reporting the unconfigured ones as such.

## Workflow follow-up

- Record the results of 4.1 to 4.3 in this PR's description, including the closed sandbox issues and `master` of
  `git-sandbox` unchanged.
- Archive the change in the Archive step of `implement-spec`. Then verify with
  `git grep -n implement-story -- ':!openspec/changes/archive'` that the living specs `spec-writing`, `pull-requests`
  and `default-branch` no longer name the skill.
