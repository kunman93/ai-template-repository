# spec-writing Specification

## Purpose
Lets the spec of a Story be written, reviewed and merged into the default branch on its own branch and PR, before any
code is written, so that the code can be built on an approved spec.

## Requirements

### Requirement: A skill writes the spec of a Story
The repository SHALL provide a workflow skill `write-spec` in `.agents/skills/write-spec`. It SHALL take a Story (an
issue number or link). Without one, it SHALL ask the user for a Story and stop, without picking an issue itself.

#### Scenario: Story given
- **WHEN** a maintainer runs `write-spec` with Story #47
- **THEN** the skill works on Story #47

#### Scenario: No Story given
- **WHEN** a maintainer runs `write-spec` without naming a Story
- **THEN** the skill asks for one, mentions that `write-story` can create one, and stops without creating a branch

#### Scenario: Change to amend given
- **WHEN** a maintainer asks `write-spec` to amend the merged change `add-foo` without naming a Story
- **THEN** the skill has no amend mode: it asks for a Story and stops without creating a branch or changing `add-foo`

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

### Requirement: Research, plan and approval
`write-spec` SHALL research with `openspec-explore` and plan with `openspec-propose` on Opus 5.5, and get the plan
approved by the user on Sonnet 5.5, naming the MINOR findings of the plan review that remain. It SHALL write
`Story: #<n>` under the proposal's title, change only the files of the OpenSpec change and continue only after the
user's explicit approval.

#### Scenario: Proposal records the Story
- **WHEN** `write-spec` creates the change for Story #47
- **THEN** the line `Story: #47` stands under the title of its `proposal.md`

#### Scenario: User requests changes
- **WHEN** the user asks for changes to the plan
- **THEN** the skill revises the change with `openspec-update-change` on Opus 5.5, runs the plan review again and asks for approval again

#### Scenario: No code on the branch
- **WHEN** the docs branch is compared with the default branch
- **THEN** every changed file is under `openspec/changes/<change-name>/`

#### Scenario: Remaining MINOR findings
- **WHEN** the plan review approves the plan with MINOR findings
- **THEN** the skill names those findings when it asks the user to approve the plan

#### Scenario: No approval yet
- **WHEN** the user has not explicitly approved the plan
- **THEN** the skill does not push the docs branch or create the PR

### Requirement: The reviewer has a spec review mode
The reviewer agent SHALL offer a spec review mode that the caller asks for. In it, the reviewer SHALL check the
OpenSpec change of the branch against its Story and its artifacts against each other, SHALL NOT report missing
implementation or tests, SHALL NOT run the Commands, and SHALL end with an explicit APPROVE or REQUEST CHANGES verdict.
On the `docs/` branch of `write-spec`, it SHALL also report any changed file outside the change and any ticked task in
the change's `tasks.md`.

#### Scenario: Missing tests are pending
- **WHEN** the reviewer reviews a docs branch in spec review mode and finds no implementation or tests for the
  specified behavior
- **THEN** it does not report them as findings

#### Scenario: Artifact contradicts the Story
- **WHEN** a requirement of the change contradicts an acceptance criterion of the Story
- **THEN** the reviewer reports it as a MAJOR finding and the verdict is REQUEST CHANGES

#### Scenario: File outside the change
- **WHEN** the docs branch of `write-spec` changes a file outside `openspec/changes/<change-name>/`
- **THEN** the reviewer reports it as a MAJOR finding

#### Scenario: Ticked task
- **WHEN** the change's `tasks.md` contains a ticked task (`- [x]`) on the docs branch of `write-spec`
- **THEN** the reviewer reports it as a MAJOR finding and the verdict is REQUEST CHANGES

#### Scenario: Reported problem not fixed
- **WHEN** the reviewer agent file is read
- **THEN** its spec review mode names no `docs/<change-name>-spec-fix` branch and has no check for a problem a spec
  fix should solve

### Requirement: write-spec reviews the plan before the user approves it
`write-spec` SHALL have a separate "Review plan" step, on Opus 5.5 between the Plan and Approve plan steps, in which
the `reviewer` subagent reviews the docs branch in spec review mode. It SHALL fix CRITICAL and MAJOR findings by
revising the proposal and repeat the review until the verdict is APPROVE, and only then ask the user to approve the
plan. A finding against the Story itself SHALL go to the user instead. The Approve plan step SHALL be the user's
approval only and run on Sonnet 5.5.

#### Scenario: CRITICAL or MAJOR finding
- **WHEN** the reviewer reports a CRITICAL or MAJOR finding in the artifacts in the Review plan step
- **THEN** the skill returns to the Plan step, fixes it and runs the review again in spec review mode before asking
  the user for approval

### Requirement: Fixes that change the plan need approval
`write-spec` SHALL revise the change on Opus 5.5 and get the user's approval again for any fix of a review, CI or PR
finding that changes a requirement, scenario, design decision or task. Only a fix of wording, consistency or
formatting that does not change meaning SHALL be committed as a plain fixup.

#### Scenario: Contradiction between design and spec
- **WHEN** a finding reports that a design decision contradicts a requirement
- **THEN** the skill revises the change with `openspec-update-change` on Opus 5.5, reviews it again and asks the user for
  approval

#### Scenario: Typo
- **WHEN** a finding reports a typo in a scenario
- **THEN** the skill fixes it with a fixup commit and runs only the reviewer pass until APPROVE, without asking for approval again

### Requirement: A plan revision after the PR resumes at the push
When the plan is revised after the PR exists, `write-spec` SHALL commit the revision as fixups or new atomic commits,
go through the plan review and get the user's approval, and resume at the push. It SHALL NOT clean up the history
again or create a second PR.

#### Scenario: PR review asks for a plan change
- **WHEN** a PR finding needs a revision of the plan, the reviewer approves the revised plan in the plan review and the
  user approves it
- **THEN** the skill pushes normally, updates the existing PR and its description, and opens no new PR

### Requirement: The spec is merged without archiving
`write-spec` SHALL create the PR, finalize the history and merge through `finish-work`, finalizing and merging only
after the user's explicit approval. It SHALL never archive the change, and every commit SHALL carry `Refs: #<n>`.

#### Scenario: Spec merged
- **WHEN** the user approves the spec PR and `ci` is green
- **THEN** the PR is merged, `openspec/changes/<change-name>/` is on the default branch unarchived, and the Story stays
  open

#### Scenario: No approval
- **WHEN** the user has not approved the spec PR
- **THEN** the skill neither finalizes nor merges

### Requirement: Finish-work never archives on a write-spec branch
The Finalize history procedure of `finish-work` SHALL skip archiving when the workflow in use is `write-spec`, although
the branch adds an unarchived change. For `implement-spec`, it SHALL archive the change the workflow names.

#### Scenario: Finalizing a spec branch
- **WHEN** Finalize history runs for `write-spec` on a branch that adds `openspec/changes/<change-name>/`
- **THEN** the change is not archived and no archive commit is created

#### Scenario: Finalizing a Story branch
- **WHEN** Finalize history runs for `implement-spec` on a branch where `openspec/changes/<change-name>/` exists
- **THEN** the change is archived and the archive is committed on the branch

### Requirement: A Story goes spec-first
`AGENTS.md` SHALL route every Story request to `write-spec` and, once its spec is merged, to `implement-spec`. It SHALL
offer no workflow that writes the spec and the code of a Story in one PR.

#### Scenario: User asks to implement a Story
- **WHEN** the user asks to work on or implement a Story, and no unarchived change on `origin/<default-branch>` names
  the Story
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
- **WHEN** the user asks for the spec and the code of a Story in one PR
- **THEN** the agent routes it like any other Story request: `implement-spec` when one unarchived change on
  `origin/<default-branch>` names the Story, and `write-spec` when none does

#### Scenario: User asks to amend a merged spec
- **WHEN** the user names a change that `write-spec` merged and asks to amend or fix it outside `implement-spec`
- **THEN** `AGENTS.md` routes it nowhere and names no `docs/<change-name>-spec-fix` branch, so the agent asks the user
  which workflow to use instead of using `write-spec` in an amend mode

#### Scenario: README names no amend mode
- **WHEN** the `write-spec` entry of `README.md` is read
- **THEN** it names no amend mode and no request to amend a merged spec

### Requirement: An explicit workflow request skips the merged-spec lookup
An explicit request for the spec of a Story or for `write-spec` SHALL be routed to `write-spec`, without the lookup for
a merged spec.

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
`write-spec` and `implement-spec` SHALL match the Story routing of `AGENTS.md`. `README.md` SHALL describe
`write-spec` without an amend mode.

#### Scenario: Skill descriptions match the routing
- **WHEN** the front-matter descriptions of `write-spec` and `implement-spec` are read
- **THEN** `write-spec` is described for a Story with no merged, unarchived spec, and `implement-spec` for a change
  that `write-spec` merged or a Story whose spec is merged

### Requirement: The amend-mode history stays archived
The archived change `openspec/changes/archive/2026-11-15-amend-merged-spec-with-write-spec/` SHALL stay unchanged as
the history of the removed amend mode.

#### Scenario: Archive untouched
- **WHEN** amend mode is removed from `write-spec`
- **THEN** every file in `openspec/changes/archive/2026-11-15-amend-merged-spec-with-write-spec/` is unchanged against
  `origin/<default-branch>`

### Requirement: Stories have one workflow
`write-spec` and `implement-spec` SHALL be the only skills that `AGENTS.md` routes a Story request to, and the only
skills that write the spec or the code of a Story. `AGENTS.md`, `README.md`, the skills, the reviewer agent and the
living specs SHALL name no Story workflow skill other than `write-story`, `write-spec` and `implement-spec`. Archived changes under `openspec/changes/archive/` SHALL stay unchanged as history.

#### Scenario: Story skills
- **WHEN** a maintainer reads the Story routing of `AGENTS.md` and lists `.agents/skills/`
- **THEN** every Story request is routed to `write-spec` or `implement-spec`, and no other skill writes the spec or
  the code of a Story

#### Scenario: Docs name only the two workflows
- **WHEN** a maintainer reads the Story skills named in `AGENTS.md`, `README.md`, `.agents/skills/`,
  `.github/agents/` and `openspec/specs/`
- **THEN** each one is `write-story`, `write-spec` or `implement-spec`

#### Scenario: Archive untouched
- **WHEN** the single-PR Story workflow is removed
- **THEN** every file under `openspec/changes/archive/` on `origin/<default-branch>` is unchanged

### Requirement: write-spec checks its workflow setup
Before each step, `write-spec` SHALL check that the main session runs the model the step names and the default agent.
On a mismatch, or when it cannot tell, it SHALL tell the user what to pick and stop. Subagent models are set by their
agent file and are not part of the check.

#### Scenario: Custom agent
- **WHEN** the main session runs a custom agent
- **THEN** the skill tells the user to switch with `/agent` and stops

#### Scenario: Model or agent cannot be told
- **WHEN** the skill cannot tell the main session model or whether a custom agent runs
- **THEN** it tells the user what to pick with `/model` or `/agent` and stops

### Requirement: A plan review finding against the Story goes to the user
When a plan review finding shows that the Story itself is wrong, `write-spec` SHALL stop revising, say whether it
thinks the Story is incomplete or changed, and wait for the user's decision and corrected Story. It SHALL revise an
incomplete Story's change and review it again. For a changed Story, it SHALL ask what to do with the docs branch, its
PR if one exists, and the change, then restart under a new, unused change name.

#### Scenario: Story contradicts itself
- **WHEN** the reviewer reports that two acceptance criteria of the Story contradict each other
- **THEN** the skill stops revising, tells the user, and waits until the user has corrected the Story issue

#### Scenario: Story incomplete
- **WHEN** the user decides that the corrected Story is incomplete (its goal and every acceptance criterion hold, and
  criteria are only added or sharpened)
- **THEN** the skill revises the change with `openspec-update-change` and runs the plan review again

#### Scenario: Story changed
- **WHEN** the user decides that the Story changed
- **THEN** the skill asks the user what to do with the docs branch, its PR if one exists, and the change, and restarts
  at its first step under a new, unused change name, and itself deletes no branch and opens no PR for the old docs
  branch
