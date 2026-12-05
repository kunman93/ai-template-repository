# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
