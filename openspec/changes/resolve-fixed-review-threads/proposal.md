# Proposal

Story: #97

## Why

The agent triages PR review findings and fixes the valid ones, but it leaves every review thread open on GitHub. On
PR #96 the maintainer had to resolve the fixed threads by hand. Until then, the open threads do not show what still
needs attention.

## What Changes

- The Read review findings procedure of the `finish-work` skill gets a step that updates the inline review threads on
  GitHub after the triage:
  - A thread of a valid finding is resolved once the push that contains its fix is done.
  - A valid finding in `write-spec` whose fix goes back through the plan steps is handled after the push that
    contains the fix.
  - A thread of a rejected finding, a nitpick, or a valid finding the user decides not to fix in this PR stays open
    and gets a reply with the reason.
  - A thread of a fixed finding gets a reply only when the reply adds value, for example when the fix is not visible
    from the diff at the thread's location. The reply then names the commit that fixes it. A fix that is obvious from
    the diff gets no reply.
- Every reply carries a hidden marker. In a later review round, a thread whose last comment is the agent's reply is
  not triaged or answered again; a new comment after the reply makes the agent triage the thread again.
- The thread query of the procedure also reads each thread's id, which resolving and replying need.
- The workflows `write-spec`, `implement-spec`, `fix-bug`, `do-chore` and `setup-repository` already handle findings
  only through this procedure, so they get the behavior without instructions of their own.

## Capabilities

### New Capabilities

_None._

### Modified Capabilities

- `pull-requests`: the agent resolves the review threads of the findings it fixed, replies to a thread only where the
  reply adds value, leaves the threads of rejected and unfixed findings open, and does not answer a thread twice.

## Impact

- `.agents/skills/finish-work/references/review-findings.md`: the thread query and the new thread step.
- `.agents/skills/finish-work/SKILL.md`: the front-matter description and the one-line summary of the Read review
  findings procedure.
- `openspec/specs/pull-requests/spec.md` (at archive).
- Replies and resolutions are made through `gh` as the authenticated user, so they show under the maintainer's account.
- Verification runs the procedure end to end in `kunman93/git-sandbox`.
