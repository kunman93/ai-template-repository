---
name: implement-spec
description: 'Implement a spec (an OpenSpec change already merged into the default branch by write-spec) on a feature/ branch: implement, review, PR, archive and merge. The PR closes the Story. Use when the user asks to implement a spec or an OpenSpec change, names a change merged by write-spec, gives a Story number whose spec is already merged, or asks to work on a Story whose spec is already merged.'
---

# Implement a Spec

Runs on a `feature/<change-name>` branch. It implements an OpenSpec change that `write-spec` merged into the default branch, and its PR closes the Story. To write the spec first, use the `write-spec` skill (`.agents/skills/write-spec`).

The whole workflow runs on Sonnet 5.5 in the main session, except a revision of the change in step 3, which runs on Opus 5.5. Steps 3 (the review of a revision) and 4 run the `reviewer` subagent, which is pinned to Opus 5.5 in its agent file. The user names the change or its Story number and moves the Story's card on the project board.

## 0. Check workflow setup

- Before step 1, check that the user has named the OpenSpec change (its name in `openspec/changes/`) or a Story number. If not, ask the user for one and stop. Do not pick a change yourself and do not start working. If the user has no spec yet, mention that the `write-spec` skill can write one.
- If the input is only digits, with or without a leading `#`, it is a Story number; `<n>` is its digits without the `#`. Resolve it before any change-name check:
  1. Fetch `<default-branch>` from origin and run `git grep -l "^Story: #<n>$" origin/<default-branch> -- 'openspec/changes/*/proposal.md' ':!openspec/changes/archive'`. Each printed path starts with `origin/<default-branch>:`; the change name is its directory under `openspec/changes/`.
  2. One match: continue with that change name.
  3. Several matches: list them, ask the user which change to implement and stop. Create no branch.
  4. No match: tell the user that Story #<n> has no merged, unarchived spec, mention that the `write-spec` skill can write one, and stop. Create no branch.
- Check that the name is kebab-case and contains no `/`. If not, ask the user for a plain change name and stop: a path such as `archive/<date>-<change-name>` would pass the next check.
- Fetch `<default-branch>` from origin and check that the change exists unarchived there: `git cat-file -e origin/<default-branch>:openspec/changes/<change-name>/proposal.md`. If it does not, tell the user that the change is not merged into the default branch, or is already archived, and stop. Do not create a branch.
- Read the Story from the line `Story: #<story>` of that proposal: `git show origin/<default-branch>:openspec/changes/<change-name>/proposal.md`. If the line is missing, ask the user for the Story number and wait.
- Before starting a step, check the main session model reported in your environment information against the model named in the step.
- If it does not match, or if you cannot tell, tell the user which model to pick with `/model` and stop.
- Also check that the main session runs the default agent, not a custom agent. If it does not, or if you cannot tell, tell the user to switch with `/agent` and stop.
- The check covers the main session only; subagent models are set by their agent file or the `model` argument.

## 1. Create feature branch

Runs on Sonnet 5.5.

- When the user asks to continue the workflow on its existing branch, run [Resume](../use-worktree/SKILL.md#resume) of `use-worktree` instead of the rest of this step.
- Otherwise, if any of these exists, tell the user, ask what to do and create no branch:
  - The branch `feature/<change-name>` locally (`git show-ref --verify refs/heads/feature/<change-name>`).
  - The branch `feature/<change-name>` on origin (`git ls-remote --exit-code --heads origin feature/<change-name>`).
- Otherwise create a branch `feature/<change-name>` based on `origin/<default-branch>`, with [Choose](../use-worktree/SKILL.md#choose) and [Create](../use-worktree/SKILL.md#create) of `use-worktree`.

## 2. Verify clean state

Runs on Sonnet 5.5. Run all commands in the Commands section of `AGENTS.md`.

## 3. Implement

Runs on Sonnet 5.5 in the main session.

- Implement the tasks from the change with the `openspec-apply-change` skill, applying TDD, and make atomic commits with the `.agents/skills/git-commit` skill, following the Engineering Principles in `AGENTS.md`. End every commit with the trailer `Refs: #<story>`.
- If the implementation shows that an artifact of the change (proposal, specs, design or tasks) is wrong or incomplete, stop and tell the user. Do not work around it.
  - If the Story itself is wrong, tell the user whether you think it is incomplete (its goal and every existing acceptance criterion hold, and criteria are only added or sharpened) or changed (anything else), with a one-sentence reason. If you are unsure, propose changed. Wait for the user's decision. Ask the user to correct the Story issue and wait until they confirm. Then:
    - Incomplete: follow "Otherwise" below.
    - Changed: `openspec-update-change` cannot fix it because it does not change a change's intent. Instead:
      1. Ask the user what to do with the merged change, this branch and the work already committed, and wait for their decision. Recommend removing the obsolete change from the default branch with `do-chore`, so it cannot be implemented later. Do not delete branches or open PRs yourself.
      2. Tell the user to write the new spec with `write-spec` under a new, unused change name. Resume this workflow only for a change merged by it.
  - Otherwise:
    1. Record `HEAD` as the baseline of the revision, unless one is already recorded. Keep it until the user approves the revision, through every review retry and every return here (for example after the user calls the Story incomplete). Record a new baseline only for a revision after that approval.
    2. Revise the artifacts with the `openspec-update-change` skill. It runs on Opus 5.5, so the model check applies.
    3. Commit the revised artifacts.
    4. Have the custom `reviewer` subagent do a spec review of the revision. Name the change, the Story and the baseline in its prompt.
       - A finding that shows the Story itself is wrong takes precedence over every other finding: go to the "If the Story itself is wrong" branch above and do not revise.
       - On any other CRITICAL or MAJOR finding, return to sub-step 2, then commit and review again until the verdict is APPROVE.
    5. After the reviewer's APPROVE, ask the user to review the revision, naming the remaining MINOR findings, and wait for their explicit approval in the conversation. Ask only after APPROVE, not after each review retry. If the user asks for changes, return to sub-step 2 and keep the baseline.
    6. Switch back to Sonnet 5.5 (the model check applies) and resume with the updated tasks.
- When done, verify the work with all commands in the Commands section of `AGENTS.md`.
- Then continue directly with step 4 (Review) without asking the user.

## 4. Review

Runs on Sonnet 5.5. The review itself runs in the `reviewer` subagent, which is pinned to Opus 5.5. No `/model` switch is needed, so start it automatically.

Once the implementation is complete, have the reviewer agent
([.github/agents/reviewer.agent.md](../../../.github/agents/reviewer.agent.md)) review the feature branch.
Run it as the custom `reviewer` subagent, not as a general-purpose or code-review agent.
Name the change and the Story in its prompt: the change's artifacts are on `origin/<default-branch>`, so they are not in the branch diff.

If there are any MAJOR findings, return to step 3 (Implement) and fix them,
then run the review again. Repeat until the reviewer approves without any MAJOR findings.

## 5. Create PR

Runs on Sonnet 5.5.

- Clean up the history, have the `reviewer` subagent review the cleaned-up commits, push the feature branch, create the PR, wait for `ci`, and handle CI failures and PR review
  findings with the `finish-work` skill (`.agents/skills/finish-work`, procedures "Create PR" and "Read review findings").
- The PR closes the Story with `Closes #<story>` and names the change.
- Do not archive until the user approves.

## 6. Archive

Runs on Sonnet 5.5.

- Wait for the user's explicit approval of the PR in the conversation. GitHub does not allow approving your own PR, so this is the approval.
- Then finalize the history, archive the change with the `openspec-archive-change` skill, push, and
  wait for `ci` with the `finish-work` skill (procedures "Archive" and "Finalize history").

## 7. Merge

Runs on Sonnet 5.5.

- Only when `ci` is green and the user has approved, merge the PR with the `finish-work` skill (procedure "Merge").
- Never merge without the user's approval.
