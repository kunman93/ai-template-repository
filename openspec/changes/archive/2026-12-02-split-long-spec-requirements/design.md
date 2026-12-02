# Design

## Context

See proposal.md (Why). The OpenSpec schema says how to split an existing long requirement:

1. Under MODIFIED, keep its header and every scenario, and cut its text down to one behavior.
2. Add each behavior that was cut as its own ADDED requirement with its own scenarios.

Main specs change only when the deltas are synced into `openspec/specs/`, by a sync or at archive.

## Goals / Non-Goals

**Goals:**

- Every requirement text in `openspec/specs/` is 500 characters or fewer, and `openspec validate --specs --strict`
  passes.
- Every rule of the two split requirements is still stated, and every scenario still exists.

**Non-Goals:**

- Changing what any rule means, or editing any skill, agent, workflow or doc.
- Fixing rules that are already out of date (see Risks).
- Making a workflow run `openspec validate --specs --strict`.

## Decisions

### Follow the schema's split method

- Each original requirement keeps its header and all its scenarios, so scenarios that now test a moved rule stay
  under the original header.
- Each ADDED requirement gets a new scenario that is true of the files today. No existing scenario is moved or
  copied.
- Alternative: move each scenario to the requirement whose rule it tests. Rejected because the schema says to keep
  every scenario under MODIFIED.

### Only wording that loses its referent changes

Rule text is copied word for word, except where a sentence no longer has the context it pointed to. These are all the
changes:

- `spec-writing`:
  - "without the lookup below" becomes "without the lookup for a merged spec", because the lookup is now a separate
    requirement.
  - "For any other Story request" becomes "For any Story request that is not such an explicit request", because the
    explicit requests are now a separate requirement.
  - "SHALL match this routing" becomes "SHALL match the Story routing of `AGENTS.md`", because the routing is now a
    separate requirement.
- `repository-setup`:
  - "It SHALL propose" becomes "The skill SHALL propose", because the new requirement starts with this sentence.
  - "for all three" becomes "for all three places", because the places are named in the original requirement.

The three `repository-setup` sentences that were cut stay together in one ADDED requirement. "Otherwise" then still
means "neither the propose case nor the already-set case", as in the original.

### Implement by syncing the deltas

- `implement-spec` syncs the deltas into the main specs with the `openspec-sync-specs` skill. The PR then shows the
  main spec diff, and validation runs on the result.
- Archive then finds the main specs already synced.
- Alternative: leave the main specs to the archive. Rejected because the PR would change no main spec, and the strict
  check could not run before the merge.

## Risks / Trade-offs

- [Stale rule] "Docs and skill descriptions match the Story routing" keeps the rule that `setup-repository` SHALL
  name `implement-spec`. The skill stopped naming it in ef39f8e. → The rule is kept as Story #73 asks, and the drift
  is reported as a separate bug. The new scenario checks only the skill descriptions, which are true today.
- [Scenarios under the original header] Some scenarios test a rule that moved to an ADDED requirement. → Accepted as
  the schema's method. The requirement names still make each rule easy to find.
