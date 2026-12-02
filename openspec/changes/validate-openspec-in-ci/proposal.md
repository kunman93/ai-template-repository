# Proposal

Story: #74

## Why

`ci.yml` runs no OpenSpec check, so a pull request can merge a spec or change that fails
`openspec validate --all --strict`. Commit c78c419 merged a requirement longer than 500 characters unnoticed (bug #67).

## What Changes

- The `ci` job installs Node and the OpenSpec CLI and runs `openspec validate --all --strict`. The job fails when the
  validation fails.
- The CLI version comes from `.openspec-version`, not the latest release. The Story asks for the version stamped in
  `.agents/skills/openspec-*/SKILL.md`, but the CLI no longer writes that stamp. Since #79 the version lives in
  `.openspec-version`, which the `update-skills` job and the `AGENTS.md` sync already use.
- `ci` fails when `.openspec-version` is missing or does not hold a plain `x.y.z` version.
- The requirement "ci passes before a stack is added" allows installing Node and the OpenSpec CLI.
- `setup-repository` replaces only the placeholder `echo` step of `ci`. It keeps the OpenSpec steps and adds no second
  checkout.
- `README.md` describes the OpenSpec validation in `ci` and tells maintainers to keep those steps.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `ci-check`: `ci` validates OpenSpec specs and changes strictly with the pinned CLI, and the "before a stack" requirement
  allows installing Node and the OpenSpec CLI.
- `repository-setup`: the proposed `ci` steps replace only the placeholder step and keep the OpenSpec validation.

## Impact

- `.github/workflows/ci.yml`: new steps for checkout, the `.openspec-version` check, Node, the OpenSpec CLI and the
  validation. The placeholder `echo` is reworded to "No stack checks configured yet".
- `.agents/skills/setup-repository/SKILL.md`: how it recognizes and replaces the `ci` placeholder step.
- `README.md`: the `ci.yml` description and Manual Setup step 3.
- Every pull request now needs network access to npm. It also depends on a valid `.openspec-version`.
