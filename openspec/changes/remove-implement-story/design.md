# Design

## Context

See proposal.md for the motivation. Outside `openspec/changes/archive/`, `implement-story` is named in these files:

- `AGENTS.md` (Implementation Workflow) and `README.md` (three places)
- the `finish-work` skill:
  - the description, the intro and the procedure list of `SKILL.md`
  - `references/create-pr.md`
  - `references/finalize-history.md`: the intro and the `implement-story` archive bullet of sub-step 4
- `.github/agents/reviewer.agent.md`: the Spec review intro. Its description also covers that workflow ("a feature
  branch that holds only the plan") without naming it.
- the living specs `spec-writing`, `pull-requests` and `default-branch`

The `implement-spec` skill already revises the change on Opus 5.5 in its Implement step and asks the user to approve
the revision, but no reviewer looks at the revision first. The reviewer's spec review mode assumes a branch that holds
only the change. It reports every file outside the change and every ticked task as MAJOR. On an `implement-spec`
branch, both are normal.

## Goals / Non-Goals

**Goals:**

- One Story workflow: `write-spec`, then `implement-spec`.
- A revision of a merged change gets the same reviewer gate as a new plan.

**Non-Goals:**

- Changing `write-spec` beyond its route for a finding against the Story (it already has its own step 0 and names no
  `implement-story`).
- Editing anything under `openspec/changes/archive/`.
- A new reviewer mode.

## Decisions

### Delete the skill instead of deprecating it

Delete `.agents/skills/implement-story/`. Do not leave a stub that redirects to the other skills.

- Why: a stub is a second Story entry point that still needs maintenance, which is exactly what the Story removes.
- Alternative: keep a one-line skill that says "use `write-spec`". Rejected (YAGNI). `AGENTS.md` already routes every
  Story request.

### A single-PR request is routed like any other Story request

A request for "spec and code in one PR" falls through to the merged-spec lookup in `AGENTS.md`: `implement-spec` if
one unarchived change names the Story, otherwise `write-spec`.

- Why: the Story asks that every request lands in one of the two workflows. The lookup already picks the right one.
- Alternative: refuse the request and ask the user. Rejected: it adds a branch to the routing for no gain.

### Extend the spec review mode for revisions

Extend the existing spec review mode instead of adding a "revision review" mode. On an `implement-spec` branch:

- The caller names the change, the Story and the baseline commit of the revision: `HEAD` before its first revision
  commit, kept until the user approves the revision.
- The reviewer reads the change's artifacts as they are on the branch, and the revision with
  `git diff <baseline>..HEAD -- openspec/changes/<change-name>/`.
- Why a baseline: a diff against `origin/<default-branch>` also holds earlier, approved revisions. A task revised then
  and ticked since would be reported as MAJOR in every later revision.
- It applies Story coverage, coherence and spec quality.
- It skips the scope check, and the ticked-task check for tasks the revision left unchanged.
- A ticked task whose text the revision changed is MAJOR: `openspec-apply-change` would skip the revised work.

The scope and ticked-task checks stay for the `docs/` branch of `write-spec`. The branch is named by its workflow, not
by its content, so a stray file on it still fails the Scope check.

- Why: the checks are the same except for the scope and ticked-task checks, which only fully apply on a spec-only
  branch. A second mode would duplicate
  the list (KISS).
- Alternative: run the normal code review mode on the revision. Rejected: it reviews code, and it would report missing
  implementation of the revised tasks.

### Where the review sits in implement-spec

In the "Otherwise" path of the Implement step:

1. Revise.
2. Commit.
3. **New:** spec review by the `reviewer` subagent. Loop on CRITICAL or MAJOR findings: revise and commit again on
   Opus 5.5, then review again.
4. Ask the user to approve, naming the remaining MINOR findings.
5. Switch back to Sonnet 5.5.

A review finding that shows the Story itself is wrong cannot be fixed by revising the change. It goes to the
existing "If the Story itself is wrong" branch of step 3, as the Plan review of the removed skill did.

The incomplete-Story path follows "Otherwise", so it gets the review too. The review runs while the main session is
still on Opus 5.5, so no extra `/model` switch is needed.

### write-spec takes over the route for a finding against the Story

`implement-story` sent a plan review finding against the Story itself to its wrong-Story handling. `write-spec` loops
on the review until APPROVE, which never ends when the Story is the defect. Step 5 of `write-spec` gets the same
choice as `implement-spec`: the user decides whether the Story is incomplete or changed.

- Incomplete: after the user corrects the Story issue, revise the change and review it again.
- Changed: ask the user what to do with the docs branch, its PR if one exists, and the change, and restart at step 1
  under a new, unused change name. Nothing is merged yet, so no `do-chore` cleanup is needed.
- Why: without it, removing `implement-story` loses this behavior, which the Story says it must not.
- Alternative: a follow-up Story. Rejected: it is one bullet in one skill, and the Story's premise depends on it.

### Verify the two new routes end to end in git-sandbox

Two behaviors that only `implement-story` had now live elsewhere: the plan review of a revision (now in `implement-spec`)
and the route for a finding against the Story (now in `write-spec`). Both are skill instructions, so the only real
test is to run the skills. Task group 4 runs both in a clone of `kunman93/git-sandbox`, as earlier workflow changes did.

- Base branch: a throwaway `sandbox/remove-implement-story-base` with this branch's files stands in for
  `<default-branch>`. `master` of git-sandbox stays unchanged.
- Planted defects make the outcome observable:
  - Scenario A: a spec and task that disagree, a revision that rewrites one of two ticked tasks, a planted MINOR
    finding, and a second revision after the rewritten task is done.
  - Scenario B: a Story whose acceptance criteria contradict each other, and a plan that keeps the contradiction so
    that the step 5 review must find it.
- Alternative: review the skill text only. Rejected: it cannot show that the review runs before the user approves, or
  that the loop stops on a Story defect.

### Living specs do not spell the removed name

The new `spec-writing` requirement "Stories have one workflow" states which Story skills exist rather than which one
is gone.

- Why: a living spec that names `implement-story` would itself break the acceptance criterion that no file outside
  the archive names it.
- How it is checked: task 5.2 greps for the name before archive. The change's own artifacts are exempt until the
  archive moves them under `openspec/changes/archive/`.

### Renamed write-spec requirement

`Research, plan and approval match implement-story` is renamed to `Research, plan and approval` through a RENAMED
delta, and its text is restated without the reference. Its new scenario "No approval yet" pins the approval gate that
the old text expressed through `implement-story`. The workflow check that "The spec gets its own docs
branch" took from `implement-story` becomes the ADDED requirement "write-spec checks its workflow setup". It covers a
wrong model, a custom agent and the case where the skill cannot tell.

## Risks / Trade-offs

- [Risk] A maintainer used to `implement-story` asks for it by name. → `AGENTS.md` names no such skill, so the request
  is routed by the merged-spec lookup like any other Story request.
- [Risk] A grep for the name finds the change's own artifacts and the living specs during implementation. The living
  specs change only when the change is archived. → Task 5.2's grep also excludes
  `openspec/changes/remove-implement-story/` and `openspec/specs/`. Never edit the living specs by hand. The Workflow
  follow-up greps again after the Archive step, without those exclusions.
- [Trade-off] Spec and code now always need two PRs and two merges. Accepted by the Story.
