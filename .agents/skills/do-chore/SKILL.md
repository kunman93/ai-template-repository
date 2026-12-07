---
name: do-chore
description: 'Do a chore (maintenance such as tooling, config, dependencies, docs, refactoring or a change to an existing requirement that the user explicitly asked for) on a chore/ branch: implement, review, PR and merge. No issue and no OpenSpec change. Use when the user explicitly asks for a chore or maintenance task that is not a Story or a bug fix.'
---

# Do a Chore

Runs on a `chore/<...>` branch for maintenance work the user explicitly asked for. It needs no issue and no OpenSpec change. It may edit `openspec/specs/` directly for text that sets no requirement and for changing an existing requirement without new behavior (step 3).

The whole workflow runs on Sonnet 5.5 in the main session. Step 4 runs the `reviewer` subagent, which is pinned to Opus 5.5 in its agent file.

## 0. Check workflow setup

- Before starting a step, check the main session model reported in your environment information against the model named in the step.
- If it does not match, or if you cannot tell, tell the user which model to pick with `/model` and stop.
- Also check that the main session runs the default agent, not a custom agent. If it does not, or if you cannot tell, tell the user to switch with `/agent` and stop.
- The check covers the main session only; subagent models are set by their agent file or the `model` argument.

## 1. Create chore branch

Runs on Sonnet 5.5.

- When the user asks to continue the workflow on its existing branch, run [Resume](../use-worktree/SKILL.md#resume) of `use-worktree` instead of the rest of this step.
- Fetch `<default-branch>` from origin.
- Create a branch `chore/<branch-name>` based on `origin/<default-branch>`, with [Choose](../use-worktree/SKILL.md#choose) and [Create](../use-worktree/SKILL.md#create) of `use-worktree`.

## 2. Verify clean state

Runs on Sonnet 5.5. Run all commands in the Commands section of `AGENTS.md`.

## 3. Implement

Runs on Sonnet 5.5 in the main session.

- If a spec in `openspec/specs/` has text that sets no requirement (names, paths, references, Purpose wording) and was wrong on `origin/<default-branch>`, or the chore makes it wrong through a behavior-neutral rename or move, edit that spec directly in the same branch and run `openspec validate --specs --strict` (if the CLI is not installed, tell the user).
- A chore may change an existing requirement or its scenarios (including renaming its header), edited directly in the same branch, as long as it keeps the requirement's purpose and adds no new behavior. If it is unclear whether the change stays within that limit, ask the user before editing. Before editing a requirement, look for a pending change that modifies it: `git grep -n -F "Requirement: <header>" origin/<default-branch> -- 'openspec/changes/*' ':!openspec/changes/archive'`. On a match, stop and tell the user: that change must be implemented first (`implement-spec`), or revised through it. Then:
  1. Update the code and tests in the same branch so they match the changed requirement.
  2. Run `openspec validate --specs --strict` (if the CLI is not installed, tell the user).
- If the chore adds or removes a requirement, a scenario or a capability, or adds new behavior (such as a scenario for a new case), stop and tell the user: it needs a Story (the `write-story` skill can create one).
- If the code on `origin/<default-branch>` behaves differently from a requirement, do not edit the spec: tell the user it is a bug (the `write-bug-report` skill can create one).
- Implement the chore, applying TDD where code changes. Make atomic commits with the `.agents/skills/git-commit` skill, following the Engineering Principles in `AGENTS.md`.
- When done, verify the work with all commands in the Commands section of `AGENTS.md`.
- Then continue directly with step 4 (Review) without asking the user.

## 4. Review

Runs on Sonnet 5.5. The review itself runs in the `reviewer` subagent, which is pinned to Opus 5.5. No `/model` switch is needed, so start it automatically.

Once the implementation is complete, have the reviewer agent
([.github/agents/reviewer.agent.md](../../../.github/agents/reviewer.agent.md)) review the chore branch.
Run it as the custom `reviewer` subagent, not as a general-purpose or code-review agent.

If there are any MAJOR findings, return to step 3 (Implement) and fix them,
then run the review again. Repeat until the reviewer approves without any MAJOR findings.

## 5. Create PR

Runs on Sonnet 5.5.

- Clean up the history, have the `reviewer` subagent review the cleaned-up commits, push the chore branch, create the PR, wait for `ci`, and handle CI failures and PR review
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
