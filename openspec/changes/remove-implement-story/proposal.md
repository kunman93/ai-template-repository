# Proposal

Story: #95

## Why

Two overlapping Story workflows exist. `implement-story` writes the spec and the code in one PR, while `write-spec`
followed by `implement-spec` does the same in two. Every change to the Story workflow has to be made twice. Removing
`implement-story` leaves one Story workflow to maintain. The only behavior lost is the single-PR path. The route for a plan review finding against the Story itself, which
only `implement-story` has, moves to `write-spec`.

## What Changes

- **BREAKING** Delete `.agents/skills/implement-story/`. A request for the spec and the code of a Story in one PR is
  no longer a workflow. It is routed like any other Story request.
- `AGENTS.md` routes every Story request to `write-spec` or `implement-spec` only.
- `write-spec` gets a route for a plan review finding that shows the Story itself is wrong, like the one
  `implement-story` has and `implement-spec` already has during implementation.
- Remove every mention of `implement-story` from these files:
  - `README.md`
  - `.github/agents/reviewer.agent.md`
  - the `finish-work` skill (`SKILL.md`, `references/create-pr.md` and `references/finalize-history.md`)
- `implement-spec` gets a plan review of a revision. When it revises the change during implementation, the `reviewer`
  subagent reviews the revision in spec review mode. It repeats until the verdict is APPROVE, before the user is
  asked to approve the revision.
- The reviewer's spec review mode also covers a revision on an `implement-spec` branch. There, code files outside the
  change and ticked tasks are expected. So the scope check is skipped, and a ticked task is reported only when the
  revision changed its text.
- The living specs no longer require or refer to `implement-story`. Requirements defined by reference to it, such as
  the workflow check and the Research, Plan and Approve plan steps of `write-spec`, stand on their own.
- Archived changes under `openspec/changes/archive/` stay unchanged.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `spec-writing`:
  - The workflow check (as a new requirement), research, plan and approval of `write-spec` are stated on their own.
  - Story routing and the explicit-request rule lose the single-PR path.
  - Finish-work archiving no longer names `implement-story`.
  - The skill descriptions and docs requirement names only `write-spec` and `implement-spec`.
  - A new requirement allows no other Story workflow skill.
  - A new requirement sends a plan review finding against the Story to the user.
  - "A Story goes spec-first by default" is renamed to "A Story goes spec-first".
- `spec-implementation`: a revision of the change gets a plan review by the `reviewer` subagent before the user
  approves it, and the spec review mode applies to such a revision.
- `pull-requests`: the Story PR and the list of workflows that open PRs no longer name `implement-story`.
- `default-branch`: the list of workflow skills that must not hard-code the default branch no longer names
  `implement-story`.

## Impact

- Removed: `.agents/skills/implement-story/SKILL.md`.
- Edited:
  - `AGENTS.md` and `README.md`
  - `.github/agents/reviewer.agent.md`
  - `.agents/skills/implement-spec/SKILL.md` and `.agents/skills/write-spec/SKILL.md`
  - `.agents/skills/finish-work/SKILL.md`, `references/create-pr.md` and `references/finalize-history.md`
- Specs: `spec-writing`, `spec-implementation`, `pull-requests` and `default-branch`.
- Verification: both new routes are run end to end in `kunman93/git-sandbox` on throwaway branches and issues,
  with `master` unchanged.
- Users who asked for spec and code in one PR now go through `write-spec`, then `implement-spec`. The two PRs take
  two merges.
