## MODIFIED Requirements

### Requirement: A Story goes spec-first by default
`AGENTS.md` SHALL route a Story to `write-spec` and, once its spec is merged, to `implement-spec` by default. It SHALL
route a Story to `implement-story`, which writes the spec and the code in one PR, only when the user asks for it.

#### Scenario: User asks to implement a Story
- **WHEN** the user asks to work on or implement a Story without asking for `implement-story` or for spec and code in
  one PR, and no unarchived change on `origin/<default-branch>` names the Story
- **THEN** the agent uses `write-spec` first, and `implement-spec` once the spec is merged

#### Scenario: Story with a merged spec
- **WHEN** the user asks to work on or implement a Story, and one unarchived change on `origin/<default-branch>` has
  `Story: #<n>` for it in its `proposal.md`
- **THEN** the agent uses `implement-spec` with that change

#### Scenario: Several merged specs for a Story
- **WHEN** more than one unarchived change on `origin/<default-branch>` names the Story
- **THEN** the agent asks the user which to implement

#### Scenario: User asks for the spec of a Story
- **WHEN** the user asks to write the spec of a Story, even when an unarchived change on `origin/<default-branch>`
  names the Story
- **THEN** the agent uses `write-spec`

#### Scenario: User asks to implement a merged spec
- **WHEN** the user asks to implement a change that `write-spec` merged
- **THEN** the agent uses `implement-spec`

#### Scenario: User asks for spec and code in one PR
- **WHEN** the user asks for `implement-story`, or for the spec and the code of a Story in one PR, even when an
  unarchived change on `origin/<default-branch>` names the Story
- **THEN** the agent uses `implement-story`

#### Scenario: User asks to amend a merged spec
- **WHEN** the user names a change that `write-spec` merged and asks to amend or fix it outside `implement-spec`
- **THEN** `AGENTS.md` routes it nowhere and names no `docs/<change-name>-spec-fix` branch, so the agent asks the user
  which workflow to use instead of using `write-spec` in an amend mode

#### Scenario: README names no amend mode
- **WHEN** the `write-spec` entry of `README.md` is read
- **THEN** it names no amend mode and no request to amend a merged spec

## ADDED Requirements

### Requirement: An explicit workflow request skips the merged-spec lookup
An explicit request for `implement-story`, for the spec and code in one PR, for the spec of a Story or for
`write-spec` SHALL be routed as asked, without the lookup for a merged spec.

#### Scenario: User names write-spec
- **WHEN** the user asks for `write-spec` by name for a Story
- **THEN** the agent uses `write-spec` without first looking for an unarchived change that names the Story

### Requirement: Other Story requests look for a merged spec first
For any Story request that is not such an explicit request, `AGENTS.md` SHALL first look for an unarchived change on
`origin/<default-branch>` whose `proposal.md` names the Story.

#### Scenario: Only an archived change names the Story
- **WHEN** the user asks to work on a Story and the only change whose `proposal.md` names it is under
  `openspec/changes/archive/`
- **THEN** the lookup finds no merged spec and the agent uses `write-spec`

### Requirement: Docs and skill descriptions match the Story routing
`AGENTS.md`, `README.md`, `finish-work` and `setup-repository` SHALL name `implement-spec`. The skill descriptions of
`write-spec` and `implement-story` SHALL match the Story routing of `AGENTS.md`. `README.md` SHALL describe
`write-spec` without an amend mode.

#### Scenario: Skill descriptions match the routing
- **WHEN** the front-matter descriptions of `write-spec` and `implement-story` are read
- **THEN** `write-spec` is described for a Story with no merged, unarchived spec, and `implement-story` only for an
  explicit request for it or for the spec and code of a Story in one PR
