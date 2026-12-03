# Tasks

## 1. OpenSpec validation in ci

- [x] 1.1 In `.github/workflows/ci.yml`, add the steps of design.md ("Steps in the ci job") to the `ci` job, in that
  order, before the placeholder `echo` step:
  - checkout
  - the version check
  - Node setup
  - the CLI install
  - `openspec validate --all --strict`

  Reword the placeholder step to the text in design.md. Leave the triggers, `permissions`, `concurrency` and
  job name unchanged. Verify that
  `ruby -ryaml -e 'YAML.load_file(".github/workflows/ci.yml")'` succeeds. Also verify that `git diff origin/main --
  .github/workflows/ci.yml` only changes lines inside `steps:`.
- [x] 1.2 Verify the version check by running its script locally in a temporary directory, with `GITHUB_OUTPUT` set
  to a temporary file:
  - `.openspec-version` holds `2.2.0`: the script succeeds and the output file holds `version=2.2.0`.
  - `.openspec-version` holds `latest`: the script fails.
  - `.openspec-version` is missing: the script fails and names `.openspec-version`.
- [x] 1.3 In `README.md`, describe `ci.yml` as a CI skeleton whose job `ci` validates OpenSpec specs and changes with
  the CLI version in `.openspec-version`. In Manual Setup step 3, say to replace the placeholder step with the stack's
  steps and keep the OpenSpec steps. Verify with `grep -n "openspec validate\|placeholder" README.md`.

## 2. setup-repository keeps the OpenSpec steps

- [x] 2.1 In `.agents/skills/setup-repository/SKILL.md`, change the `ci` steps placeholder of the classification table
  from "the single `echo` step" to the `echo` step as the last step after all of the template's checkout, version check,
  Node setup, CLI install and validation steps and no other, each recognized by its kind and not by its action version, as design.md
  ("setup-repository placeholder detection") says, and quote the reworded placeholder text `echo "No stack checks configured yet. ..."`. In step 2 (Decide), say that the proposed `ci` steps
  replace only the placeholder step with toolchain setup and the Commands, keep the OpenSpec steps, and add no
  second checkout. Verify that `grep -n "single \`echo\`" .agents/skills/setup-repository/SKILL.md` prints nothing and that
  `grep -n "OpenSpec" .agents/skills/setup-repository/SKILL.md` shows both places.

## 3. Integration

- [x] 3.1 Verify that `openspec validate --all --strict` passes locally with CLI `2.2.0` and exits non-zero in a
  temporary copy of the repository where one requirement description is longer than 500 characters.
- [x] 3.2 Verify on the PR that the `ci` check succeeds, and that its log shows the version check, the install of
  `@fission-ai/openspec@2.2.0` and the validation.

## Workflow follow-up

- Archive the change with `implement-spec`, which syncs the `ci-check` and `repository-setup` deltas into the main
  specs.
- After the archive, verify that `openspec validate --all --strict` still passes.
