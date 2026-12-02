# Proposal

Story: #73

## Why

`openspec validate --specs --strict` fails on the default branch. Two main spec requirements are longer than 500
characters:

- `spec-writing`: "A Story goes spec-first by default" (795 characters).
- `repository-setup`: "The default branch is read, not assumed" (582 characters).

Any workflow that checks the specs strictly fails on these two, even when it did not touch them. They came in through
c78c419 and the archive in decc3dd.

## What Changes

- Split "A Story goes spec-first by default" in `spec-writing`:
  - It keeps its header and all its scenarios, and states only the default routing.
  - New requirements state the rest: explicit requests routed as asked without the lookup, the lookup for a merged
    spec for any other Story request, and the docs and skill descriptions that match the routing.
- Split "The default branch is read, not assumed" in `repository-setup`:
  - It keeps its header and all its scenarios, and states reading GitHub's branch and treating the three places as one
    change.
  - A new requirement states when GitHub's branch is proposed, and how a set or mismatched branch is reported.
- No rule is dropped or changed in meaning, and no existing scenario is removed. Each new requirement gets its own
  scenarios.
- No skill, agent, workflow or doc changes. The files already behave as the split requirements say, except the stale
  rule that `setup-repository` names `implement-spec`, which is kept on purpose (see design.md, Risks).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `spec-writing`: "A Story goes spec-first by default" is split into four requirements with the same rules.
- `repository-setup`: "The default branch is read, not assumed" is split into two requirements with the same
  rules.

## Impact

- `openspec/specs/spec-writing/spec.md` and `openspec/specs/repository-setup/spec.md`, once the deltas are synced.
- `openspec validate --specs --strict` passes on the default branch.
