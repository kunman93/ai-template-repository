## MODIFIED Requirements

### Requirement: The spec gets its own docs branch
`write-spec` SHALL run its workflow check, derive a kebab-case change name from the Story, and create the branch
`docs/<change-name>-spec` from `origin/<default-branch>` with the `use-worktree` skill. It SHALL ask for another name
when that change or branch already exists. It SHALL then verify the clean state with the Commands of `AGENTS.md`. When
the user asks to continue the spec on its existing branch, it SHALL resume that branch with `use-worktree` instead.

#### Scenario: New Story
- **WHEN** `write-spec` starts on a Story whose derived change name is unused
- **THEN** it creates `docs/<change-name>-spec` from `origin/<default-branch>` and tells the user the name

#### Scenario: Name already taken
- **WHEN** `openspec/changes/<change-name>/` exists on `origin/<default-branch>`, or `docs/<change-name>-spec` exists
  locally or on origin, and the user did not ask to continue the spec
- **THEN** the skill asks the user for another name and creates no branch until it has one

#### Scenario: Continue the spec
- **WHEN** the user asks to continue the spec of a Story and `docs/<change-name>-spec` is checked out in a worktree
- **THEN** the skill finds the branch by the `Story: #<n>` line of the `proposal.md` that the branch adds, continues in that
  worktree and does not ask for another name

#### Scenario: Wrong main session model
- **WHEN** a step runs on a different main session model than the one the step names
- **THEN** the skill tells the user which model to pick with `/model` and stops

#### Scenario: Amend mode keeps the name
- **WHEN** `write-spec` creates its branch
- **THEN** the branch is `docs/<change-name>-spec`, and the skill never creates a `docs/<change-name>-spec-fix` branch
