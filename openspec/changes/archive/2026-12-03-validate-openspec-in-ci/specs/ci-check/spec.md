# Spec Delta

## MODIFIED Requirements

### Requirement: ci passes before a stack is added
Until a repository adds its own build, test and lint steps, the `ci` check SHALL pass, when `.openspec-version` holds a plain
`x.y.z` version and every spec and change passes strict validation, without installing any toolchain or dependencies other than Node and the OpenSpec CLI that the OpenSpec validation needs.

#### Scenario: Template without a stack
- **WHEN** the `ci` check runs on a repository that has not added a stack, whose `.openspec-version` holds a plain
  `x.y.z` version and whose specs and changes pass strict validation
- **THEN** the check succeeds

## ADDED Requirements

### Requirement: ci validates OpenSpec specs and changes strictly
The `ci` check SHALL run `openspec validate --all --strict` and SHALL fail when the validation fails.

#### Scenario: Spec fails strict validation
- **WHEN** a pull request to the default branch adds a requirement whose description is longer than 500 characters
- **THEN** the `ci` check fails on it

#### Scenario: Specs and changes are valid
- **WHEN** a pull request to the default branch leaves every spec and change valid under strict validation
- **THEN** the OpenSpec validation in the `ci` check succeeds

### Requirement: ci uses the recorded OpenSpec CLI version
The `ci` check SHALL install the OpenSpec CLI at the version recorded in `.openspec-version` on the checked-out commit,
not the latest release. It SHALL fail when `.openspec-version` is missing or does not hold a plain `x.y.z` version.

#### Scenario: Version recorded
- **WHEN** `.openspec-version` on the checked-out commit holds `2.2.0` and a newer CLI is released
- **THEN** the `ci` check validates with OpenSpec CLI `2.2.0`

#### Scenario: OpenSpec update pull request
- **WHEN** a pull request raises the version in `.openspec-version`
- **THEN** the `ci` check on that pull request validates with the raised version

#### Scenario: Version file missing
- **WHEN** `.openspec-version` does not exist on the checked-out commit
- **THEN** the `ci` check fails and names the missing file

#### Scenario: Version not plain
- **WHEN** `.openspec-version` holds `latest`
- **THEN** the `ci` check fails without installing the OpenSpec CLI
