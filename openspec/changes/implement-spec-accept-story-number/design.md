# Design

## Context

Step 0 of `implement-spec` checks a change name, then checks that the change exists unarchived on
`origin/<default-branch>` and reads the Story from its proposal. The routing in `AGENTS.md` already finds the change
for a Story with:

```sh
git grep -l "^Story: #<n>$" origin/<default-branch> -- 'openspec/changes/*/proposal.md' ':!openspec/changes/archive'
```

## Goals / Non-Goals

**Goals:**

- Resolve a Story number to a change name at the start of step 0, then run the existing checks unchanged.

**Non-Goals:**

- Changing the routing in `AGENTS.md`. It still sends a Story with no merged spec to `write-spec`; the skill only
  stops in that case.
- Accepting an issue URL. The Story asks for a number.

## Decisions

- **Telling the inputs apart:** an input that matches `#?[0-9]+` is a Story number; anything else is a change name.
  A change name is derived from a Story title, so an all-digit name does not occur in practice.
- **Reuse the `AGENTS.md` lookup** rather than listing `openspec/changes/` and reading every proposal: it is one
  command, already proven, and excludes the archive. The change name is the directory of each matching path.
- **Resolve, then reuse the existing checks:** after one match, the skill continues with the change name as if the
  user had given it. The kebab-case, merged and Story-line checks then pass or fail as before, so no second code path
  exists. The Story line read from that proposal is the given number by construction.
- **Stop on several matches** rather than pick one, in line with `AGENTS.md` and the rule that the skill never picks
  a change itself.

## Risks / Trade-offs

- [The lookup in `AGENTS.md` and the skill could drift apart] → Both use the same command; a later change to one
  should change both. Duplication is at two places, below the rule of three.
