# Tasks

## 1. Sync and verify the main specs

- [x] 1.1 Sync the deltas of this change into `openspec/specs/spec-writing/spec.md` and
  `openspec/specs/repository-setup/spec.md` with the `openspec-sync-specs` skill. Verify that
  `git diff --stat origin/main -- openspec/specs` lists only these two files.
- [x] 1.2 Verify that `openspec validate --specs --strict` reports `Totals: 9 passed, 0 failed (9 items)`.
- [x] 1.3 Verify that no requirement text in `openspec/specs/` is longer than 500 characters: for every spec id from
  `openspec list --specs --json`, `openspec show <id> --type spec --json --no-scenarios` has no requirement whose
  `text` is longer than 500.
- [x] 1.4 Verify that every scenario is still there unchanged: `git diff origin/main -- openspec/specs` removes no
  line except lines of the two original requirement texts.
- [x] 1.5 Verify that every sentence of the two original requirement texts on `origin/main` is still stated in its
  spec, word for word, or with only the wording changes named in design.md ("Only wording that loses its referent
  changes").

## Workflow follow-up

- Archive the change with `implement-spec`. Archive finds the main specs already synced.
- After the archive, verify again that `openspec validate --specs --strict` passes.
