---
name: setup-repository
description: 'Apply the project-specific Setup of a repository created from this template: default branch, Commands, ci job steps, security advisory link, stack skills and the ci ruleset. Asks before every change, keeps values that are already set, and can be run again. Use when the user asks to set up or configure a repository created from the template.'
---

# Set Up a Repository

Fills in the placeholders of a repository created from the template. Changes go through the `chore/setup-repository`
branch and a reviewed PR. The skill only fills in placeholders and leaves every other value as it is.

The whole workflow runs on Sonnet 5.5 in the main session. Step 5 runs the `reviewer` subagent, which is pinned to Opus 5.5 in its agent file.

## 0. Check workflow setup

- Before starting a step, check the main session model reported in your environment information against the model named in the step.
- If it does not match, or if you cannot tell, tell the user which model to pick with `/model` and stop.
- Also check that the main session runs the default agent, not a custom agent. If it does not, or if you cannot tell, tell the user to switch with `/agent` and stop.
- The check covers the main session only; subagent models are set by their agent file or the `model` argument.
- The skill needs `git` and `gh`, plus the project's own tools to run its Commands. If `gh` is not signed in, tell the user and stop.

## 1. Gather

Runs on Sonnet 5.5. Read only; change nothing.

- When `git worktree list` shows `chore/setup-repository` checked out in a worktree other than the main checkout,
  continue in that worktree whatever the branch, position or uncommitted changes of the main checkout. Run the
  uncommitted-changes check below, the reads and every later step up to the Merge there, following
  [Work](../use-worktree/SKILL.md#work) of `use-worktree`. Check 2 counts it as "On `chore/setup-repository`".
- If `git status` shows uncommitted changes, tell the user to commit or stash them and stop.

1. `gh repo view --json nameWithOwner,defaultBranchRef,viewerPermission`: the default branch (called `<gh-default>`
   here), the repository and the user's permission. Then `git fetch origin +refs/heads/<gh-default>:refs/remotes/origin/<gh-default>` (the
   explicit destination keeps `origin/<gh-default>` current even in a single-branch clone). When the fetch fails,
   report the fetch error, change nothing and stop.
2. Check the branch, so the working tree is the tree the skill commits from:
   - On `chore/setup-repository`: continue.
   - On `<gh-default>` with `HEAD` equal to `origin/<gh-default>`: continue, unless `chore/setup-repository` exists
     locally or on `origin` (`git ls-remote --heads origin chore/setup-repository`). Then stop and tell the user to
     switch to it (fetching it first with
     `git fetch origin +refs/heads/chore/setup-repository:refs/remotes/origin/chore/setup-repository` when it exists only
     on `origin`) or delete it.
   - On `<gh-default>` behind `origin`: stop and tell the user to fast-forward it from `origin`.
   - On `<gh-default>` ahead of or diverged from `origin`: stop and tell the user to move the local commits to another
     branch and reset `<gh-default>` to `origin/<gh-default>`. Never suggest pushing to the default branch.
   - On any other branch: stop and tell the user to switch to `<gh-default>` or to `chore/setup-repository`.
3. Check that `AGENTS.md` (with its Repository and Commands sections), `.github/workflows/ci.yml` and
   `.github/ISSUE_TEMPLATE/config.yml` exist. When one is missing, change nothing and tell the user that the
   repository was not created from the template. Never add a missing file or section.
4. Read:
   - The values in `AGENTS.md` (Repository and Commands sections), `.github/workflows/ci.yml` (both `branches`
     filters and the steps of the `ci` job) and `.github/ISSUE_TEMPLATE/config.yml` (security advisory URL).
   - The manifests in the repository root (for example `package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`,
     `pom.xml`, `build.gradle`, `Makefile`).
   - The effective rules on the default branch: `gh api repos/{owner}/{repo}/rules/branches/<gh-default>`. If GitHub
     refuses it (for example on a private repository without a paid plan), the ruleset step is "cannot do" with
     GitHub's message, and the ruleset is not offered.

Classify each Setup step. A value is a placeholder only if it is the template's value:

| Setup step     | Placeholder                                                                  |
|----------------|------------------------------------------------------------------------------|
| Default branch | `main` in `AGENTS.md` and in both `ci.yml` filters                           |
| Commands       | `_not configured_`, per command                                              |
| `ci` steps     | the template's `ci` steps, with the placeholder `echo` step last (see below) |
| Security link  | an advisory URL whose `owner/repo` is not the current repository             |
| Ruleset        | no effective `required_status_checks` rule with context `ci`                 |

- Anything else counts as set.
- `ci` steps: the template's `ci` job holds these steps and no other, recognized by kind and not by action version:
  1. `actions/checkout`.
  2. The step that reads `.openspec-version`.
  3. `actions/setup-node`.
  4. The `@fission-ai/openspec` install.
  5. `openspec validate`.
  6. `echo "No stack checks configured yet. ..."`, which must be last.
- Default branch: the Repository section of `AGENTS.md` and both `ci.yml` filters are one value.

  | The three places                            | Outcome                                       |
  |---------------------------------------------|-----------------------------------------------|
  | all `main`, and `<gh-default>` differs      | to change: propose `<gh-default>`             |
  | all name `<gh-default>`                     | already set                                   |
  | anything else                               | not done: list each place and its value       |

Show one overview with every Setup step (default branch, Commands, `ci` steps, security link, stack skills, ruleset)
marked "to change", "already set", "not done" or "cannot do", with the reason.

## 2. Decide the changes

Runs on Sonnet 5.5. Ask about each change one at a time, showing the current and the proposed value. Record each
confirmed change; write nothing and run no command here (including `gh skill install` and the trial run of a command),
because step 3 applies them after it has created the branch. A declined change stays unchanged and is reported as not done.

- **Default branch:** propose `<gh-default>` for the Repository section of `AGENTS.md` and both `ci.yml` filters as one
  change, confirmed or declined as a whole, and remove the `TODO` comments on the filters. When this step ends not
  done (the places disagree or the user declined), stop before any other Setup step and go to step 8: report every
  other step as not done because the default branch is unsettled.
- **Commands:** propose each unset command only from what a manifest defines or what its tool standardizes. When there
  is no recognized manifest or a command is unclear, ask the user; never invent one. Step 3 runs each confirmed
  command once and shows any failure before writing it.
- **`ci` steps:** derive them from the confirmed Commands. Replace only the placeholder step with toolchain setup and
  the commands, keep the OpenSpec steps, add no second checkout and keep the job name `ci`.
- **Security link:** propose the advisory URL of the current repository when the link points elsewhere.
- **Stack skills:** ask which stack skills to add; suggest none of your own. Step 3 installs each named skill with
  `gh skill install <source> --dir .agents/skills` when given a GitHub source, or copy it from a path the user gives,
  and reference it in `AGENTS.md` next to the sentence about stack skills in Engineering Principles, or at the end of
  the file's list of skills or instructions when it has no such sentence. Never change or reference a skill that is
  already under `.agents/skills/`: report a named skill whose directory already exists as already set, and neither
  reinstall nor reference it. When the user names none, report the step as not done.
- **Ruleset:** decided here, created in step 7. Offer it only when all of these hold; otherwise report it as not done
  with the reason:
  - `viewerPermission` is `ADMIN`.
  - `ci.yml`, as it will be after a confirmed default-branch change, has a job named `ci` whose `pull_request` trigger
    covers `<gh-default>`, because requiring a check that never runs keeps every PR pending.
  - No effective rule already requires `ci` (then it is already set).

## 3. Branch and commit

Runs on Sonnet 5.5. Skip this step when no file change was confirmed.

- Never commit on the default branch; it is read-only.
- On `chore/setup-repository`, commit there. On `<gh-default>`, create `chore/setup-repository` from
  `origin/<gh-default>` with [Choose](../use-worktree/SKILL.md#choose) and [Create](../use-worktree/SKILL.md#create)
  of `use-worktree`. This is the only place that asks where to run, so a run with nothing to change asks nothing.
- In the checkout where `chore/setup-repository` is, run each confirmed command once and show any failure before writing it, install the
  confirmed stack skills, and apply every confirmed change. Derive the `ci` steps only from the commands still
  confirmed after the trial run. Only a failed command or skill install is dropped, never the default-branch change.
- Commit with the `.agents/skills/git-commit` skill, one logical change per commit.
- When this run created `chore/setup-repository`, the user dropped changes and nothing is left to commit, ask whether to abandon the branch. Delete nothing on
  your own.
  - Yes: in a worktree, run [Abandon](../use-worktree/SKILL.md#abandon) (remove the worktree, keep the branch, give the
    delete command). In the current checkout, switch back to `<gh-default>`, keep the branch and give the delete
    command. If git refuses because of files a command created, report them and ask.
  - No: keep the branch and its checkout, and report where they are.
  - Either way, skip the rest of step 3 and steps 4 to 6 (no PR exists) and continue at step 7 from the main checkout, which still creates a confirmed ruleset because it does not depend on the branch.
- Check that `ci.yml` is still valid YAML with a job named `ci`.

## 4. Check for a PR

Runs on Sonnet 5.5. If `chore/setup-repository` does not exist or has no commits that are not on
`origin/<gh-default>`, there is nothing to review or merge: skip steps 5 and 6 and continue with step 7.

## 5. Review

Runs on Sonnet 5.5. Have the custom `reviewer` subagent
([.github/agents/reviewer.agent.md](../../../.github/agents/reviewer.agent.md)), pinned to Opus 5.5, review the
branch; start it automatically. If there are any MAJOR findings, fix them with fixup commits (step 3) and run the
review again until there are none.

## 6. PR and merge

Runs on Sonnet 5.5.

- Clean up the history, have the `reviewer` subagent review the cleaned-up commits, push the branch, create the PR, wait for `ci`, and handle CI failures and PR review findings
  with the `finish-work` skill (procedures "Create PR" and "Read review findings").
- Wait for the user's explicit approval of the PR in the conversation. Then finalize the history and merge with the
  `finish-work` skill (procedures "Finalize history" and "Merge"). Never merge without the user's approval and a green
  `ci`.

## 7. Ruleset

Runs on Sonnet 5.5 from the main checkout (the Clean up of `use-worktree` has removed the worktree after the merge), after the merge of step 6, or right away when there was no PR, so a `ci` that does not run yet on
`<gh-default>` cannot block the Setup PR. Skip it unless the user confirmed it in step 2. If the PR is not merged,
report the step as not done for that reason (a reason found in step 1 or 2 is reported as well).

Create it with `gh api -X POST repos/{owner}/{repo}/rulesets`: target `branch`, enforcement `active`, ref condition
`~DEFAULT_BRANCH`, one `required_status_checks` rule for the context `ci`. Never change an existing ruleset. If GitHub
refuses (for example rulesets on a private repository without a paid plan), report the step as not done with GitHub's
message.

## 8. Final report

Runs on Sonnet 5.5 from the main checkout. Report every Setup step as done, already set, or not done with the reason, and remind the user
to describe the project in `README.md` and that a Story by default goes through `write-spec` and then
`implement-spec`. When nothing changed, only report: no branch, commit or PR.
