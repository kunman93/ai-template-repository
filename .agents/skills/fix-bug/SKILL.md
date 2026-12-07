---
name: fix-bug
description: 'Fix a bug (a GitHub issue created from the bug report form) on a fix/ branch: reproduce with a failing test, fix, review, PR and merge. No OpenSpec change. Use when the user asks to fix, debug or work on a bug report or names a bug issue number.'
---

# Fix a Bug

Runs on a `fix/<...>` branch. It needs a bug report (an issue number or link); ask for one and stop if missing, and do not pick an issue yourself. If the user has none, mention that the `write-bug-report` skill (`.agents/skills/write-bug-report`) can create one; never create a bug report as a free-form issue.

The whole workflow runs on Sonnet 5.5 in the main session. Step 4 runs the `reviewer` subagent, which is pinned to Opus 5.5 in its agent file. The user names the bug report and moves its card on the project board.

## 0. Check workflow setup

- Before step 1, check that the user has provided the bug report (an issue number or link). If not, ask the user for one and stop. Do not pick an issue yourself and do not start working.
- Before starting a step, check the main session model reported in your environment information against the model named in the step.
- If it does not match, or if you cannot tell, tell the user which model to pick with `/model` and stop.
- Also check that the main session runs the default agent, not a custom agent. If it does not, or if you cannot tell, tell the user to switch with `/agent` and stop.
- The check covers the main session only; subagent models are set by their agent file or the `model` argument.

## 1. Create fix branch

Runs on Sonnet 5.5.

- When the user asks to continue the workflow on its existing branch, run [Resume](../use-worktree/SKILL.md#resume) of `use-worktree` instead of the rest of this step.
- Fetch `<default-branch>` from origin.
- Create a branch `fix/<branch-name-based-on-issue>` based on `origin/<default-branch>`, with [Choose](../use-worktree/SKILL.md#choose) and [Create](../use-worktree/SKILL.md#create) of `use-worktree`.

## 2. Verify clean state

Runs on Sonnet 5.5. Run all commands in the Commands section of `AGENTS.md`.

## 3. Implement

Runs on Sonnet 5.5 in the main session.

- Reproduce and find the root cause directly. Treat a `Proposed fix` in the bug report as a hint only: still reproduce the bug and confirm the root cause yourself, and tell the user when the fix you find differs from the proposed one. If a spec in `openspec/specs/` has text that sets no requirement (names, paths, references, Purpose wording) and was wrong on `origin/<default-branch>`, or the fix makes it wrong through a behavior-neutral rename or move, edit that spec directly in the same branch and run `openspec validate --specs --strict` (if the CLI is not installed, tell the user). If the code on `origin/<default-branch>` behaves differently from a requirement, the code is the bug: do not edit the spec. If the fix needs a change to an existing requirement or its scenarios (including renaming its header) that keeps the requirement's purpose and adds no new behavior, edit the spec directly in the same branch, update the code and tests to match, run `openspec validate --specs --strict` (if the CLI is not installed, tell the user), and tell the user which requirement changed and why. If it is unclear whether the change stays within that limit, ask the user before editing. Before editing a requirement, look for a pending change that modifies it: `git grep -n -F "Requirement: <header>" origin/<default-branch> -- 'openspec/changes/*' ':!openspec/changes/archive'`. On a match, stop and tell the user: that change must be implemented first (`implement-spec`), or revised through it. If the fix adds or removes a requirement, a scenario or a capability, or adds new behavior, stop and tell the user: it is a change, not a bug, and needs a Story (the `write-story` skill can create one).
- Write a failing test that reproduces the bug (TDD), then fix it. Take its assertion from `Expected` in the bug report; if it is missing or `_No response_`, ask the user instead of guessing. Make atomic commits with the `.agents/skills/git-commit` skill, following the Engineering Principles in `AGENTS.md`.
- When done, verify the work with all commands in the Commands section of `AGENTS.md`.
- Then continue directly with step 4 (Review) without asking the user.

## 4. Review

Runs on Sonnet 5.5. The review itself runs in the `reviewer` subagent, which is pinned to Opus 5.5. No `/model` switch is needed, so start it automatically.

Once the implementation is complete, have the reviewer agent
([.github/agents/reviewer.agent.md](../../../.github/agents/reviewer.agent.md)) review the fix branch.
Run it as the custom `reviewer` subagent, not as a general-purpose or code-review agent.

If there are any MAJOR findings, return to step 3 (Implement) and fix them,
then run the review again. Repeat until the reviewer approves without any MAJOR findings.

## 5. Create PR

Runs on Sonnet 5.5.

- Clean up the history, have the `reviewer` subagent review the cleaned-up commits, push the fix branch, create the PR, wait for `ci`, and handle CI failures and PR review
  findings with the `finish-work` skill (`.agents/skills/finish-work`, procedures "Create PR" and "Read review findings").
- Do not finalize until the user approves.

## 6. Finalize

Runs on Sonnet 5.5.

- Wait for the user's explicit approval of the PR in the conversation. GitHub does not allow approving your own PR, so this is the approval.
- Then finalize the history, push, and wait for `ci` with the `finish-work` skill (procedure "Finalize history"). There is no OpenSpec change to archive.

## 7. Merge

Runs on Sonnet 5.5.

- Only when `ci` is green and the user has approved, merge the PR with the `finish-work` skill (procedure "Merge").
- Never merge without the user's approval.
