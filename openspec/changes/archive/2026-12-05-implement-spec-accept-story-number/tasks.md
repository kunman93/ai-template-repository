# Tasks

## 1. Accept a Story number in implement-spec

- [x] 1.1 In `.agents/skills/implement-spec/SKILL.md` step 0, make these edits:
  - Accept a change name or a Story number (`#<n>` or `<n>`). Without either, ask for one and stop, as before.
  - For a Story number: fetch `<default-branch>` and run the `git grep` lookup from `design.md`. One match: continue
    with that change name. Several: list them, ask which change to implement and stop. None: say the Story has no
    merged, unarchived spec, mention `write-spec`, and stop without creating a branch.
  - Keep the existing checks for a change name unchanged.
  - Verify by reading step 0 against every scenario of the delta spec.
- [x] 1.2 Update the front-matter description and the intro sentence ("The user names the change") of
  `.agents/skills/implement-spec/SKILL.md` to name the Story number as an input. Verify with
  `grep -n "Story number" .agents/skills/implement-spec/SKILL.md`.
- [x] 1.3 Dry-run the lookup against `origin/<default-branch>` for a Story with one merged spec and for one with none,
  and check that it prints one path and nothing. Verify with the command output.

## Workflow follow-up

- Archive the change in `implement-spec` after the user approves the PR.
