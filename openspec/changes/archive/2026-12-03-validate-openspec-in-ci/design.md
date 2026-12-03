# Design

## Context

- `ci.yml` has one job, `ci`, with one placeholder step: `echo "No checks configured yet. ..."`. It has no checkout.
- `.openspec-version` holds the CLI version (`2.2.0`). The `openspec` job of `update-skills.yml` rewrites it with the
  latest CLI and regenerates the skills in the same PR. The `AGENTS.md` sync installs it locally only when it is a
  plain `x.y.z` version.
- `setup-repository` recognizes the `ci` placeholder as "the single `echo` step" and proposes "checkout, toolchain
  setup, then the commands".
- `openspec validate --all --strict` passes on `main` today. It passes on an empty `openspec/` but fails when no
  `openspec/` root exists.

## Goals / Non-Goals

**Goals:**

- One `ci` job with the OpenSpec validation in front of the stack steps.

**Non-Goals:**

- A separate job or workflow for OpenSpec. The ruleset requires only `ci`, and a second check would not be required.
- Caching npm or the CLI. The install is small, and a cache adds config to maintain.
- Skipping the validation when no OpenSpec file changed. Every template repository uses OpenSpec, and a path filter
  would let a CLI upgrade merge without validation.

## Decisions

### Steps in the ci job

The steps run in this order. The placeholder step stays last:

1. `actions/checkout@v7` with `persist-credentials: false`.
2. A step that reads `.openspec-version` and fails when the file is missing or does not hold a plain `x.y.z` version.
   It writes the version to a step output.
3. `actions/setup-node@v7` with `node-version: lts/*`.
4. `npm install --global --ignore-scripts @fission-ai/openspec@<version>`, with the version passed through an
   environment variable rather than interpolated into the script.
5. `openspec validate --all --strict`.
6. The placeholder `echo` step, reworded to `echo "No stack checks configured yet. Add this repository's build,
   test and lint steps here."`. The old text "No checks configured yet" is no longer true once `ci` validates
   OpenSpec.

Why:

- Steps 1, 3 and 4 match the `openspec` job of `update-skills.yml` (`checkout@v7`, `setup-node@v7`, `lts/*`,
  `--ignore-scripts`). First-party `actions/*` use a major tag there too, so `ci.yml` does the same.
- Validating the version before the install fails fast with a clear message (`::error::`). It also keeps PR-controlled
  file content out of the shell command, as the `AGENTS.md` sync does. The alternative, letting `npm` fail on a bad
  version, gives a less clear error and accepts tags such as `latest`.
- The placeholder stays last, so `setup-repository` can replace it in place and the stack steps run after checkout.

### Version source

`.openspec-version` on the checked-out commit, not on the default branch. An OpenSpec update PR then validates with
the version it introduces, together with the skills it regenerates. Alternatives:

- Stamps in `SKILL.md`: the CLI no longer writes them (#79).
- `@latest`: a new CLI release could break `ci` on an unchanged repository.

### setup-repository placeholder detection

The skill treats the `ci` job as not configured when it holds all of the template's checkout, version check, Node, CLI
install and validation steps, followed by the placeholder step as the last step, and no other step. It recognizes each step by its kind:
`actions/checkout` and `actions/setup-node` without their version, the step that reads `.openspec-version`, the
`@fission-ai/openspec` install and `openspec validate`. Dependabot bumps the action versions monthly, so matching the
exact text would stop recognizing the template. A placeholder that is not last would put the stack steps before the
checkout, so that job counts as set. It replaces only the placeholder step with toolchain setup
and the commands, and adds no second checkout. Any other content counts as set, as today. The requirement "Only placeholder
values are changed" already says "the placeholder step of the `ci` job", so it needs no change.

## Risks / Trade-offs

- [Every PR now depends on the npm registry] → `ci` fails on an npm outage. Rerunning the job is enough; the same
  dependency exists in `update-skills.yml`.
- [A strict-validation failure on `main` blocks every PR] → It passes today, and an OpenSpec update PR runs the new CLI
  before merge, so a stricter CLI shows up on that PR, not on `main`.
- [A maintainer replaced the whole `ci` job before this change] → The skill sees it as set and leaves it, so that
  repository gets no OpenSpec validation until the maintainer adds it. `README.md` tells them to keep the steps.
- [A stack also needs Node] → Its own `setup-node` step after the validation can set another version. The global
  OpenSpec install has already run by then.
