# Proposal

Story: #98

## Why

`implement-spec` takes only the name of an OpenSpec change. A maintainer who knows the Story number has to look up the
change name first, although every merged spec already names its Story in the `Story: #<n>` line of its
`proposal.md`. `AGENTS.md` already does this lookup for a plain request to work on a Story, but a direct
`/implement-spec #<n>` stops and asks for a change name.

## What Changes

- `implement-spec` accepts a Story number (`#<n>` or `<n>`) as well as a change name.
- For a Story number, it looks up the unarchived change on `origin/<default-branch>` whose `proposal.md` has the line
  `Story: #<n>`, with the same lookup that `AGENTS.md` uses:
  - One match: it works on that change.
  - Several matches: it asks the user which change to implement and stops.
  - No match: it tells the user that the Story has no merged, unarchived spec, mentions `write-spec`, and stops
    without creating a branch.
- A change name works as before, and so does a call with neither input.

## Capabilities

### New Capabilities

_None._

### Modified Capabilities

- `spec-implementation`: the skill takes a change name or a Story number, and a Story number resolves to its merged,
  unarchived change.

## Impact

- `.agents/skills/implement-spec/SKILL.md`: front-matter description, intro and step 0.
- `openspec/specs/spec-implementation/spec.md` (at archive).
- `AGENTS.md` stays unchanged: a plain request to work on a Story with no merged spec still goes to `write-spec`.
  The stop for no match applies when `implement-spec` itself gets a Story number.
