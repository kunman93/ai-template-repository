# Spec Delta

## MODIFIED Requirements

### Requirement: A skill implements a merged spec
The repository SHALL provide a workflow skill `implement-spec` in `.agents/skills/implement-spec`. It SHALL take the
name of an OpenSpec change or the number of a Story. Without either, it SHALL ask the user for one explicitly and
stop, without picking a change itself.

#### Scenario: Change given
- **WHEN** a maintainer runs `implement-spec` with the change `add-foo`
- **THEN** the skill works on `openspec/changes/add-foo/`

#### Scenario: No change given
- **WHEN** a maintainer runs `implement-spec` without naming a change or a Story
- **THEN** the skill asks for one, mentions that `write-spec` can write one, and stops without creating a branch

#### Scenario: Change name is a path
- **WHEN** the change name is not kebab-case or contains `/`, such as `archive/2026-01-01-add-foo`
- **THEN** the skill asks for a plain change name and stops without creating a branch

## ADDED Requirements

### Requirement: A Story number resolves to its merged spec
When `implement-spec` is given a Story number (`#<n>` or `<n>`), it SHALL fetch the default branch and look for the
unarchived changes on `origin/<default-branch>` whose `proposal.md` has the line `Story: #<n>`. It SHALL go on only
with exactly one match, and SHALL create no branch otherwise. An input of only digits, with or without a leading `#`,
SHALL be treated as a Story number and resolved before the change-name checks.

#### Scenario: One merged spec
- **WHEN** a maintainer runs `implement-spec` with `#48` and exactly one unarchived change on
  `origin/<default-branch>`, `add-foo`, has `Story: #48` in its `proposal.md`
- **THEN** the skill works on `openspec/changes/add-foo/` for Story #48

#### Scenario: Number without hash
- **WHEN** a maintainer runs `implement-spec` with `48`
- **THEN** the skill treats it like `#48`, not as a change name

#### Scenario: Several merged specs
- **WHEN** more than one unarchived change on `origin/<default-branch>` has `Story: #48` in its `proposal.md`
- **THEN** the skill lists them, asks the user which change to implement, and stops without creating a branch

#### Scenario: No merged spec
- **WHEN** no unarchived change on `origin/<default-branch>` has `Story: #48` in its `proposal.md`, including when
  only an archived change or an unmerged branch has it
- **THEN** the skill tells the user that Story #48 has no merged, unarchived spec, mentions that `write-spec` can
  write one, and stops without creating a branch
