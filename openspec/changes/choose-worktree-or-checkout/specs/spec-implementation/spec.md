## MODIFIED Requirements

### Requirement: The code gets its own feature branch
`implement-spec` SHALL create `feature/<change-name>` from `origin/<default-branch>` with the `use-worktree` skill and
verify the clean state with the Commands of `AGENTS.md`. If that branch already exists locally or on origin, it SHALL
tell the user, ask what to do, and create no branch. When the user asks to continue the implementation on its existing
branch, it SHALL resume that branch with `use-worktree` instead.

#### Scenario: New branch
- **WHEN** `feature/<change-name>` exists neither locally nor on origin
- **THEN** the skill creates it from `origin/<default-branch>`

#### Scenario: Branch already exists
- **WHEN** `feature/<change-name>` exists locally or on origin and the user did not ask to continue the implementation
- **THEN** the skill tells the user, asks what to do, and creates no branch

#### Scenario: Continue the implementation
- **WHEN** the user asks to continue the implementation of a change and `feature/<change-name>` is checked out in a
  worktree
- **THEN** the skill continues in that worktree and does not ask what to do
