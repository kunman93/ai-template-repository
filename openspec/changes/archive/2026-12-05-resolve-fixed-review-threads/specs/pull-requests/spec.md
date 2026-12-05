## ADDED Requirements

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
