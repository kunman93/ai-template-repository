# spec-implementation Specification

## Purpose
Lets a spec that `write-spec` merged into the default branch be implemented, reviewed, archived and merged on its own
branch and PR, which closes the Story.

## Requirements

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

### Requirement: Only a merged, unarchived change is implemented
`implement-spec` SHALL fetch the default branch and stop, without creating a branch, if the change does not exist
unarchived on `origin/<default-branch>`.

#### Scenario: Change merged and unarchived
- **WHEN** `openspec/changes/<change-name>/proposal.md` exists on `origin/<default-branch>`
- **THEN** the skill goes on

#### Scenario: Change not merged
- **WHEN** the change exists only on an unmerged `docs/` branch or locally
- **THEN** the skill tells the user that the change is not on the default branch and stops

#### Scenario: Change already archived
- **WHEN** the change exists only under `openspec/changes/archive/` on `origin/<default-branch>`
- **THEN** the skill tells the user that the change is not unarchived on the default branch and stops

### Requirement: The proposal names the Story
`implement-spec` SHALL read the Story from the `Story: #<n>` line of the change's `proposal.md` on
`origin/<default-branch>`. If the line is missing, it SHALL ask the user for the Story number and wait.

#### Scenario: Story line present
- **WHEN** the proposal of the change contains `Story: #48`
- **THEN** the skill works for Story #48

#### Scenario: Story line missing
- **WHEN** the proposal has no `Story: #<n>` line
- **THEN** the skill asks the user for the Story number and does not go on until it has one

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

### Requirement: Every step runs on its model
`implement-spec` SHALL run the model and agent checks of its step 0 before each step: Sonnet 5.5 in the main session,
except a revision of the change, which runs on Opus 5.5. On a mismatch, or when the model or agent cannot be told, it
SHALL tell the user what to pick and stop.

#### Scenario: Wrong main session model
- **WHEN** a step runs on a different main session model than the one the step names
- **THEN** the skill tells the user which model to pick with `/model` and stops

#### Scenario: Custom agent
- **WHEN** the main session runs a custom agent
- **THEN** the skill tells the user to switch with `/agent` and stops

### Requirement: Implement, review, PR, archive and merge
`implement-spec` SHALL implement the change's tasks with `openspec-apply-change`, have the `reviewer` subagent review
the branch until no MAJOR finding remains, and create the PR, archive the change and merge through `finish-work`.
Every commit SHALL carry `Refs: #<n>`. It SHALL archive and merge only after the user's explicit approval.

#### Scenario: PR closes the Story
- **WHEN** the skill creates the PR for the change of Story #48
- **THEN** the PR closes #48 and names the change

#### Scenario: Merged
- **WHEN** the user approves the PR and `ci` is green
- **THEN** the change is archived under `openspec/changes/archive/` on the branch and the PR is merged

#### Scenario: No approval
- **WHEN** the user has not approved the PR
- **THEN** the skill neither archives nor merges

### Requirement: A wrong spec goes to the user
When the implementation shows that an artifact of the change is wrong or incomplete, `implement-spec` SHALL stop and
tell the user. If the Story itself is wrong, the user SHALL decide whether it is incomplete or changed. The skill
SHALL NOT work around a wrong artifact.

#### Scenario: Artifact wrong, Story right
- **WHEN** an artifact is wrong but the Story holds
- **THEN** the skill revises the change with `openspec-update-change` on Opus 5.5, commits the revision, has the
  revision reviewed until the verdict is APPROVE, and resumes only after the user approves it

#### Scenario: Story incomplete
- **WHEN** the user decides that the Story is incomplete (its goal and every acceptance criterion hold, and criteria
  are only added or sharpened)
- **THEN** after the user confirms the corrected Story, the skill amends the change with `openspec-update-change`, has
  the revision reviewed until the verdict is APPROVE, and resumes only after the user approves the revision

#### Scenario: Story changed
- **WHEN** the user decides that the Story changed
- **THEN** the skill asks the user what to do with the merged change, the branch and the committed work, tells the user
  to write a new spec with `write-spec` under a new change name, and itself deletes no branch and opens no PR

### Requirement: Finish-work archives the implemented change
On an `implement-spec` branch, the Finalize history procedure of `finish-work` SHALL archive the change the workflow
names, although the change was added on the default branch. If an earlier run already archived it, it SHALL skip. If
the change is neither unarchived nor archived on the branch, it SHALL tell the user and archive nothing.

#### Scenario: Finalizing an implement-spec branch
- **WHEN** Finalize history runs for `implement-spec` and `openspec/changes/<change-name>/` exists on the branch
- **THEN** the change is archived and the archive is committed on the branch

#### Scenario: Repeat run
- **WHEN** Finalize history runs again for `implement-spec` and `openspec/changes/archive/<date>-<change-name>/`
  exists on the branch
- **THEN** no second archive is attempted

#### Scenario: Change missing and not archived
- **WHEN** Finalize history runs for `implement-spec` and the change exists neither under `openspec/changes/` nor
  under `openspec/changes/archive/` on the branch
- **THEN** the skill tells the user and archives nothing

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

### Requirement: A revision gets a plan review before approval
After `implement-spec` commits a revision of the change, the `reviewer` subagent SHALL review the revision in spec
review mode before the user is asked to approve it. On any CRITICAL or MAJOR finding, the skill SHALL revise the change
again on Opus 5.5, commit, and repeat the review until the verdict is APPROVE. A finding that shows the Story itself is
wrong SHALL go to the handling of a wrong Story instead. The skill SHALL then tell the user which MINOR findings remain.

#### Scenario: MAJOR finding in a revision
- **WHEN** the reviewer reports a MAJOR finding in a revision of the change
- **THEN** the skill revises the change again and runs the review again, and does not ask the user to approve the
  revision while the verdict is REQUEST CHANGES

#### Scenario: Finding against the Story
- **WHEN** the reviewer reports that the revision cannot meet the Story because the Story itself is wrong
- **THEN** the skill handles it as a wrong Story and asks the user to decide whether the Story is incomplete or changed

#### Scenario: Revision approved by the reviewer
- **WHEN** the reviewer approves a revision with MINOR findings
- **THEN** the skill asks the user to approve the revision and names the remaining MINOR findings

### Requirement: Spec review of a revision on a feature branch
On a `feature/` branch of `implement-spec`, the reviewer's spec review mode SHALL review the named change as revised on
the branch against its Story and its artifacts against each other. The caller SHALL name the change, the Story and the
revision's baseline commit. The reviewer SHALL NOT report code outside the change, missing implementation or ticked
tasks unchanged since the baseline. It SHALL report a ticked task whose text the revision changed.

#### Scenario: Code on the branch
- **WHEN** the reviewer reviews a revision on an `implement-spec` branch that also changes files outside
  `openspec/changes/<change-name>/`
- **THEN** it does not report those files as findings

#### Scenario: Tasks already done
- **WHEN** the change's `tasks.md` on the branch contains ticked tasks that the revision did not change
- **THEN** the reviewer does not report them as findings

#### Scenario: Revised task still ticked
- **WHEN** the revision changes the text of a task that stays ticked
- **THEN** the reviewer reports it as a MAJOR finding, because the revised work would be skipped

#### Scenario: Baseline kept through review retries
- **WHEN** the skill commits a fix of a revision the user has not approved yet, after a MAJOR finding or after the user
  calls the Story incomplete
- **THEN** the next review uses the same baseline commit as the first review of that revision

#### Scenario: Task revised by an earlier revision
- **WHEN** a ticked task was changed by an earlier, approved revision and the current revision leaves it unchanged
- **THEN** the reviewer does not report it as a finding

#### Scenario: Revision contradicts the Story
- **WHEN** a revised requirement contradicts an acceptance criterion of the Story
- **THEN** the reviewer reports it as a MAJOR finding and the verdict is REQUEST CHANGES
