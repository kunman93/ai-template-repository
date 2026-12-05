# pull-requests Specification

## Purpose
Gives every pull request the same structure, filled out completely by the agent that opens it, so that a reviewer knows
what a PR is about, how it was verified and what it closes before starting the review.

## Requirements

### Requirement: One generic pull request template
The repository SHALL have a single pull request template, `.github/pull_request_template.md`, with the sections
Description, Type of change, Related issues, Testing steps, Screenshots / evidence and Checklist. Its options and
checklist items SHALL NOT assume a language, framework or stack. `README.md` SHALL list it among the included files.

#### Scenario: Template sections
- **WHEN** a reader opens `.github/pull_request_template.md`
- **THEN** it contains exactly the sections Description, Type of change, Related issues, Testing steps,
  Screenshots / evidence and Checklist, in that order

#### Scenario: Type of change matches the workflows
- **WHEN** a reader looks at the Type of change section
- **THEN** it offers Story, Bug fix and Chore, matching the `feature/` and `docs/` branches of a Story, the `fix/`
  branches and the `chore/` branches, and a separate Breaking change option

#### Scenario: Stack-agnostic checklist
- **WHEN** a reader looks at the Checklist section
- **THEN** its items refer to the workflow (reviewer approval, the Commands in `AGENTS.md`, documentation, the OpenSpec
  change) and none names a specific language, framework or tool chain

#### Scenario: Template is listed in the README
- **WHEN** a reader looks at "What is included" in `README.md`
- **THEN** it lists `.github/pull_request_template.md`

### Requirement: The agent fills out every section
When the agent creates a pull request, it SHALL use the template as the PR body and fill every section from the
branch's commits, diff and linked issue. The body SHALL contain no empty sections, placeholders or template comments. A
section that does not apply SHALL say `n/a`.

#### Scenario: Story PR
- **WHEN** the agent creates the PR for a Story with `implement-spec`
- **THEN** every section has content derived from the branch, Type of change marks Story, Related issues closes the
  Story's issue, and the Description names the OpenSpec change

#### Scenario: Spec PR
- **WHEN** the agent creates the spec PR for a Story with `write-spec`
- **THEN** Type of change marks Story, Related issues refers to the Story with `Refs #<n>` and does not close it, the
  Description names the OpenSpec change, and the OpenSpec item of the Checklist is ticked

#### Scenario: Section that does not apply
- **WHEN** the agent creates a PR for a change without visible output, such as a documentation change
- **THEN** the Screenshots / evidence section says `n/a`

#### Scenario: Chore without an issue
- **WHEN** the agent creates the PR for a chore that has no issue
- **THEN** the Related issues section says `n/a`

#### Scenario: No leftovers from the template
- **WHEN** the agent has created a PR
- **THEN** its body contains no HTML comments and no placeholder such as `#[issue-number]`

### Requirement: Checkboxes state only the truth
The agent SHALL tick a checkbox in the PR body only when the statement is true for the branch, and SHALL leave a
checklist item that does not apply unticked with `n/a` next to it.

#### Scenario: Unconfigured commands
- **WHEN** the Commands in `AGENTS.md` are not configured
- **THEN** the checklist item about the Commands is unticked with `n/a` instead of claiming they pass

#### Scenario: Chore without an OpenSpec change
- **WHEN** the agent creates the PR for a bug fix or chore
- **THEN** the checklist item about the OpenSpec change is unticked and marked `n/a`

### Requirement: The description stays current
After creating a PR, the agent SHALL update its description whenever pushed changes make any section inaccurate.

#### Scenario: Fix after review
- **WHEN** the agent pushes a fix for a CI failure or review finding that changes what the description states
- **THEN** it updates the affected sections of the PR description

#### Scenario: Archived OpenSpec change
- **WHEN** the agent archives the OpenSpec change of a Story and pushes
- **THEN** any path to the change in the PR description points to its location under `openspec/changes/archive/`

### Requirement: All workflows open PRs the same way
The `write-spec`, `implement-spec`, `fix-bug`, `do-chore` and `setup-repository` workflows SHALL create pull requests
only through the Create PR procedure of the `finish-work` skill, so they get the template without instructions of
their own.

#### Scenario: Any workflow reaches PR creation
- **WHEN** a spec, the implementation of a spec, a bug fix, a chore or a repository setup reaches its Create PR step
- **THEN** the PR is created by the `finish-work` Create PR procedure and follows the template

### Requirement: Fixed review threads are resolved
When the agent handles the findings of a PR review, it SHALL resolve the inline review thread of each finding that it
fixed, once the push that contains the fix is done. The `write-spec`, `implement-spec`, `fix-bug`, `do-chore` and
`setup-repository` workflows SHALL handle review findings only through the Read review findings procedure of the
`finish-work` skill, which defines this behavior once.

#### Scenario: Valid finding is fixed
- **WHEN** the agent has pushed the fix for a valid finding raised in an inline review thread
- **THEN** that thread is resolved on GitHub

#### Scenario: Thread is resolved only after the push
- **WHEN** the agent has committed the fix for a valid finding but not pushed it yet
- **THEN** the finding's thread is still open

#### Scenario: Fix pushed after a plan revision
- **WHEN** a valid finding in `write-spec` changes meaning, so its fix goes back through the plan steps and is pushed
  only after the plan is approved again
- **THEN** its thread gets no reply before that push, and is resolved after it

#### Scenario: Finding already fixed when triaged again
- **WHEN** a later review round reads an open thread without a reply from the agent, and its finding is already fixed
  on the branch
- **THEN** the agent treats it as a valid, fixed finding and resolves the thread

#### Scenario: Any workflow handles review findings
- **WHEN** a spec, the implementation of a spec, a bug fix, a chore or a repository setup has PR review findings
- **THEN** the findings are handled by the `finish-work` Read review findings procedure, and fixed threads are
  resolved the same way in every one of these workflows

### Requirement: Unfixed review threads stay open with a reason
The agent SHALL NOT resolve the thread of a finding that it rejected or did not fix. It SHALL reply to such a thread
with the reason, so the user can decide whether to resolve it.

#### Scenario: Rejected finding
- **WHEN** the agent rejects a finding raised in an inline review thread
- **THEN** the thread stays open and has a reply that gives the reason for the rejection

#### Scenario: Declined nitpick
- **WHEN** the agent triages a finding as a nitpick, which it does not fix
- **THEN** the thread stays open and has a reply that says why it is not fixed

#### Scenario: Valid finding postponed by the user
- **WHEN** the user decides not to fix a valid finding in this PR, including a plan revision that the user drops
- **THEN** the thread stays open and has a reply that gives the reason

### Requirement: Thread replies only where they add value
The agent SHALL reply to the thread of a fixed finding only when the reply tells the reader something the diff at the
thread's location does not show, for example that the fix is in another place or differs from the suggestion. Such a
reply SHALL name the commit that contains the fix, and SHALL be posted only after the thread is resolved. The agent
SHALL NOT reply to a thread whose fix is obvious from the diff at its location.

#### Scenario: Obvious fix
- **WHEN** the agent fixes a finding with a change at the thread's location that does what the finding asks
- **THEN** the resolved thread has no reply from the agent

#### Scenario: Fix outside the thread's location
- **WHEN** the agent fixes a finding with a change in a file or place that the thread does not point to
- **THEN** the resolved thread has one reply from the agent that names the commit containing the fix

#### Scenario: Resolving a fixed thread fails
- **WHEN** the agent cannot resolve the thread of a fixed finding whose fix is outside the thread's location
- **THEN** the thread stays open without a reply from the agent, the agent tells the user, and the next review round
  triages the thread again and resolves it

### Requirement: Answered threads are not answered twice
Every reply the agent posts to a review thread SHALL carry a marker that the agent can recognise in a later session,
also when it posts under the same account as the user. In a later review round, the agent SHALL NOT triage again or
reply again to an open thread whose last comment ends with its marker, and SHALL triage a thread again when a comment
follows its reply.

#### Scenario: Second review round without new comments
- **WHEN** a later review round reads a thread that the agent answered and that has no comment after that reply
- **THEN** the agent does not triage it again and posts no second reply

#### Scenario: New comment after the agent's reply
- **WHEN** a later review round reads a thread in which a comment follows the agent's reply
- **THEN** the agent triages the finding again with that comment and handles the thread by the new triage
