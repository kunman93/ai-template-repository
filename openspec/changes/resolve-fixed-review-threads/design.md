# Design

## Context

- The Read review findings procedure (`.agents/skills/finish-work/references/review-findings.md`) reads review
  summaries, PR comments and inline review threads. It triages every finding as valid, nitpick or rejected and fixes
  only the valid ones with fixup commits. It never writes to GitHub.
- Its thread query reads `isResolved`, `path`, `line` and the comment bodies, but not the thread `id`. The GraphQL
  mutations `resolveReviewThread` and `addPullRequestReviewThreadReply` both need that id.
- The five workflow skills reach this procedure through their Create PR step. None has its own instructions for
  findings, so changing the procedure changes all of them.

## Goals / Non-Goals

**Goals:**

- After the procedure, the open threads of a PR are exactly the findings that still need the user's attention.
- The rules live in one place, the procedure.

**Non-Goals:**

- Review summaries and PR comments outside threads. GitHub cannot resolve them. They are still only reported to the
  user, as today.
- Threads that the procedure did not read: already resolved threads, and threads past the first page of 100.
- Resolving the thread of a finding that is not fixed on the user's behalf, even after the user agrees with the
  reason. The user resolves it.

## Decisions

### One new step in the Read review findings procedure

- Add step 5, "Update the review threads", that applies the triage to each thread the procedure read. It handles each
  thread at most once per round. Step 4 runs it right after the round's last push, before it waits for `ci`:
  - Valid and fixed (in this push or already on the branch): resolve the thread. Then, only when the reply adds
    value, reply. See "Resolve before replying".
  - Valid, but the user decides not to fix it in this PR, including a plan revision the user drops: reply with the
    user's reason and leave the thread open.
  - Nitpick (the procedure never fixes one) or rejected: reply with the reason and leave the thread open.
- When nothing is pushed, step 5 runs once the user has made every decision the triage needs, for example after
  dropping a plan revision.
- A finding the agent was unsure about is handled after the user's answer.
- In a later round, an open thread without a reply from the agent whose finding is already fixed on the branch counts
  as valid and fixed, and is resolved.
- Alternative: a sentence in each workflow skill. Rejected: the Story asks for one definition, and all five already
  delegate to this procedure.

### A fix after a plan revision is handled at the push that contains it

- In `write-spec`, a valid finding that changes meaning is the Implement step's "anything else": it goes back through
  `write-spec` steps 4 to 6, and step 6 resumes at the push. That push is the push of step 4 of the procedure for
  this round, so step 5 runs after it. Step 5 says so in one sentence, and no workflow skill needs its own text.
- Until that push, the thread gets nothing. If the session ends before it, the thread has no marker, so the next round
  triages it again, finds the fix if it is pushed, and resolves it.
- Alternatives:
  - A "fix pending" reply with its own marker, resolved by a check after every push. Rejected: it needs a second
    marker and a second rule outside the procedure, its reply cannot name the fixing commit, and a dropped revision
    leaves a false "pending" reply.
  - A sentence in `write-spec` step 6. Rejected: the rule would live outside the procedure.

### Resolve after the push, not after `ci`

- The Story ties resolving to the push. A thread is resolved once its fix is on GitHub, where the reader can see it.
- A `ci` failure caused by the fix is handled by Wait for CI with another fixup commit. The finding is still fixed, so
  the thread does not reopen.
- Alternative: wait for green `ci` first. Rejected: it delays every thread for a check that is not about the finding.

### When a reply adds value

- Rule for a fixed finding: reply only when the diff at the thread's location does not show the fix by itself.
  Examples:
  - The fix is in another file or place than the thread points to.
  - The fix differs from what the finding suggested.
  - One fix covers several threads, and this thread is not where the change is.
- Such a reply is one or two sentences and names the commit that contains the fix by its short SHA.
- A finding that is not fixed always gets a reply with the reason, in one or two sentences. This is the
  same reason the agent gave the user in the triage.
- Alternative: always reply "Fixed in <sha>", as on PR #96. Rejected: the Story asks for no reply on obvious fixes;
  the reply would only repeat the diff.

### A hidden marker on every reply

- The procedure loops: after the push, the user reports the next review round, and the thread query returns every
  open thread again, including those the agent answered.
- The agent posts under the maintainer's account, so the comment author cannot tell its replies from the user's.
- Every reply the agent posts ends with the HTML comment `<!-- agent-triage -->`. GitHub does not render it, and the
  thread query returns it in the comment body, also in a later session.
- The query reads the last comment of each thread with an aliased `comments(last: 1)`, next to the existing
  `comments(first: 50)`, so the check also works on a thread with more than 50 comments.
- In a later round:
  - An open thread whose last comment ends with the marker, ignoring trailing whitespace, is skipped: no new triage
    and no second reply.
  - A thread with a comment after the marker is triaged again with that comment, for example when the user asks for
    a fix anyway, and handled by the new triage.
- Alternatives:
  - A visible prefix such as "Agent:". Rejected: it adds noise to every reply for a purpose only the agent has.
  - Remembering the replies in the conversation. Rejected: it fails in a new session.

### Resolve before replying

- For a fixed finding, step 5 resolves the thread first and posts the optional reply only after the resolve succeeds.
- A marked reply on an open thread then always means the finding stays open on purpose, so the skip rule of "A hidden
  marker on every reply" is safe.
- An interruption, a failed mutation or an ended session, leaves one of two states:
  - Before the resolve: the thread is open without a marker, so the next round triages it again, finds the fix on the
    branch and resolves it.
  - After the resolve, before the reply: the thread is resolved without its optional reply. A failed reply mutation
    is told to the user. After an ended session, the reply is lost: later rounds do not read resolved threads. See
    Risks / Trade-offs.
- Alternative: reply first, then resolve. Rejected: a failed resolve leaves an open thread whose last comment ends
  with the marker, which every later round skips, so the fixed thread is never resolved.

### Commit names in replies are the pushed commits that contain the fix

- The reply names the pushed commit that contains the fix. After the first push this is usually a `fixup!` commit,
  which Finalize history squashes later, so its SHA leaves the branch. A finding that is a new logical change gets a
  new atomic commit instead (`finish-work`, Create PR, "After the first push"). Its SHA usually changes too, since
  Finalize history rewrites it when it squashes an earlier fixup or rebases onto a newer default branch.
- GitHub usually keeps force-pushed commits reachable from the PR timeline, and the reply matters mainly during the
  review, before Finalize history.
- Alternative: name the commit by its subject. Rejected: a `fixup!` subject repeats the target's subject and does not
  identify the fix, and one rule for both kinds of commit is simpler. The short SHA links to the exact diff.

### GraphQL mutations through `gh`

- Add `id` to the thread nodes of the existing query.
- Reply with `addPullRequestReviewThreadReply(input: {pullRequestReviewThreadId, body})`.
- Resolve with `resolveReviewThread(input: {threadId})`.
- Write both as `gh api graphql` commands in the procedure, in the same style as the existing query.
- If a mutation fails, tell the user which thread and the error, and continue with the other threads. Do not retry
  through another channel. If the resolve of a fixed thread fails, post no reply to that thread.
- Alternative: the REST reply endpoint. Rejected: REST cannot resolve a thread, so GraphQL is needed anyway, and one
  API keeps the procedure short.

### Verify end to end in git-sandbox

- The behavior is a skill instruction, so the only real test is to run the procedure on a real PR. Task group 2 does
  that in a clone of `kunman93/git-sandbox`, as earlier workflow changes did.
- A throwaway base branch with this branch's skill files stands in for `<default-branch>`. `master` stays unchanged.
- Four planted threads make each outcome observable: an obvious fix, a fix in another file, a rejected finding and a
  declined nitpick. A fifth thread, a valid finding the maintainer postpones, checks the postponed case.
  A second review round checks that answered threads get no second reply, and that a new comment
  makes the agent triage a thread again.
- The agent and the maintainer share an account, so the checks count comments instead of reading authors.

## Risks / Trade-offs

- [Replies and resolutions show under the maintainer's account, since `gh` acts as the authenticated user] → The
  replies stay short and factual. The user sees every reason in the triage first.
- [Whether a fix is "obvious" is a judgment] → The procedure gives concrete cases, and the verification plants one of
  each kind.
- [A wrong triage resolves a thread that still needs attention] → The user sees the triage before the push and can
  reopen the thread on GitHub and add a comment to it, so the next round triages it again. Reopening alone is not
  enough: the next round would skip the thread or resolve it again.
- [A session that ends between the resolve and the reply loses the optional reply of a fixed thread, and the
  scenario "Fix outside the thread's location" is then not met] → Accepted: the thread is correctly resolved, the
  fix is in the PR, and the window is two consecutive calls.
