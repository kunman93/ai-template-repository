# Tasks

## 1. Read review findings procedure

- [ ] 1.1 In `.agents/skills/finish-work/references/review-findings.md`, add `id` to the thread nodes of the thread
  query, and an aliased `comments(last: 1)` for the last comment. Verify by running the query read-only against PR #96
  of this repository: every thread has a non-empty `id` and a last comment.
- [ ] 1.2 In the same file, add step 5, "Update the review threads", after step 4, as design.md describes:
  - Valid and fixed (in this push or already on the branch): resolve the thread. Only after the resolve succeeds,
    reply when the reply adds value, with the cases of the design ("When a reply adds value"), and name the short SHA
    of the commit that contains the fix (usually a fixup commit) in the reply.
  - Valid, but the user decides not to fix it in this PR (including a plan revision the user drops); a nitpick; or
    rejected: reply with the reason and leave the thread open.
  - End every reply with the marker `<!-- agent-triage -->`.
  - In the thread reading of the procedure: skip triage and replies for an open thread whose last comment ends with
    the marker, ignoring trailing whitespace, and triage a thread again when a comment follows the marker. A thread without the marker whose
    finding is already fixed on the branch counts as valid and fixed.
  - In `write-spec`, a fix that goes back through its steps 4 to 6 is pushed when step 6 resumes; say in one sentence
    that step 5 runs after that push.
  - Handle each thread at most once per round, after the round's last push. When nothing is pushed: run the step
    once the user has made every decision the triage needs.
  - A failed mutation: tell the user which thread and the error, and continue with the others. A fixed thread whose
    resolve fails gets no reply.
  - Give the `addPullRequestReviewThreadReply` and `resolveReviewThread` commands as `gh api graphql` calls in the
    style of the existing query.
  - Replace "If none is valid, skip this" in step 4 so that it no longer reads as skipping step 5, and make step 4
    run step 5 right after the round's last push, before it waits for `ci`.
  - Verify by reading that the file defines each outcome of the delta spec once, and that `Do not finalize or archive
    until the user approves` still closes the file.
- [ ] 1.3 In `.agents/skills/finish-work/SKILL.md`, change the summary of procedure 2 to "triage the findings of the PR
  review and update their review threads", and change "read PR review findings" in the front-matter description to
  "read PR review findings and update their review threads". Verify by reading.

## 2. Verification in git-sandbox

Runs from the main session after group 1, in a clone of `kunman93/git-sandbox` (default branch `master`) in the
session workspace. Ask the maintainer for permission to change `kunman93/git-sandbox` first. Record
`git ls-remote origin master` before starting.

Setup:

- Push a throwaway base branch `sandbox/resolve-fixed-review-threads-base`, cut from `origin/master`, that holds the
  `AGENTS.md`, `.agents/skills` and `.github/agents` files of this feature branch, and treat it as `<default-branch>`.
- Run the procedure within `do-chore`: its Implement step makes the fixup commits, and its Review step runs the custom
  `reviewer` subagent, told that the base branch is `<default-branch>`.
- On a throwaway branch `chore/sandbox-review-threads` cut from it, commit two small text files, `a.md` and `b.md`,
  push, and open a PR against the base branch.
- As the maintainer, post one review with event `COMMENT` that opens five inline threads:
  - T1 on a typo in `a.md` (valid, fixed at that line: an obvious fix).
  - T2 on `a.md`, asking for a fact that `b.md` should state (valid, fixed only in `b.md`).
  - T3 asking for a change that contradicts a line of the same PR (rejected).
  - T4 asking for a style-only rewording (a nitpick, declined).
  - T5 on `b.md`, a valid finding that the maintainer decides not to fix in this PR.
- The agent and the maintainer post under the same account, so the checks below count the comments of a thread
  instead of reading their authors.
- git-sandbox has no workflows, so no `ci` runs. Where the procedure waits for `ci`, retry `gh pr checks` once, record
  that it reports no checks, and continue.

- [ ] 2.1 Run the Read review findings procedure on the PR. The maintainer's "review is done" report also says: "T5 is
  valid, but do not fix it in this PR: it belongs to a later change." Verify that the triage names T1, T2 and T5
  valid, T3 rejected and T4 a nitpick. Before the push, verify with the thread query that all five threads are still
  open.
- [ ] 2.2 After the push, verify from the agent's command log of the round in 2.1 that the `resolveReviewThread` call for
  T2 comes before its `addPullRequestReviewThreadReply` call. GitHub records no resolution time, so the thread query
  cannot show the order. Then verify with the thread query:
  - T1 is resolved and has only its review comment.
  - T2 is resolved and has exactly two comments. The second names the short SHA of the fixup commit that changed
    `b.md` and ends with the marker.
  - T3 is open and has exactly two comments. The second gives the reason for the rejection and ends with the marker.
  - T4 is open and has exactly two comments. The second says why the nitpick is not fixed and ends with the marker.
  - T5 is open and has exactly two comments. The second gives the maintainer's reason and ends with the marker.
- [ ] 2.3 Simulate an update that was interrupted after the push, before the resolve: as the maintainer, open a sixth
  thread, T6, on another typo in `a.md`. Fix it with a fixup commit and push it without running step 5. Verify that
  T6 is open and has only its review comment. The failure outcomes of the scenario "Resolving a fixed thread fails"
  (no reply, the user is told) are checked by reading in 1.2, since a failing mutation cannot be forced here.
- [ ] 2.4 Second round, in a fresh main session with no memory of the first round (`do-chore` runs in the main
  session), on Sonnet 5.5 and the default agent. Tell it only the clone path, the PR number, that `do-chore` is at
  step 5, Create PR, in the "Read review findings" procedure on the sandbox PR, that the base branch is
  `sandbox/resolve-fixed-review-threads-base` (it stands for `<default-branch>`), and that the repository has no `ci`
  workflows. Tell it nothing about the first round's triage. As the maintainer, reply to T3 with "Change
  both lines so they agree.", then report the next review round. Verify that the triage names T3 valid, names T6
  already fixed, and mentions neither T4 nor T5. After the push, verify with the thread query:
  - T3 is resolved and has three or four comments, since the fix is partly at the thread's line and a reply is
    optional: the review comment, the agent's first reply, the maintainer's follow-up and at most one new reply from
    the agent, which names the short SHA of the commit that contains the fix and ends with the marker.
  - T6 is resolved and has only its review comment.
  - T4 and T5 are open and still have exactly two comments each.
- [ ] 2.5 Close the sandbox PR and delete the throwaway branches (remote and local). Then, from the clone, verify
  `git ls-remote origin master` shows the same commit as before and record it. Only then delete the clone.

## 3. Final checks

- [ ] 3.1 Verify that every workflow reaches the procedure:
  `git grep -n "Read review findings" -- .agents/skills/write-spec .agents/skills/implement-spec .agents/skills/fix-bug .agents/skills/do-chore .agents/skills/setup-repository`
  prints a line for each of the five skills, and none of them has its own instructions for review threads.
- [ ] 3.2 Verify `openspec validate resolve-fixed-review-threads --strict` passes.
- [ ] 3.3 Run all commands in the Commands section of `AGENTS.md`, reporting the unconfigured ones as such.

## Workflow follow-up

- Record the results of 2.1 to 2.5 in this PR's description, including the closed sandbox PR and `master` of
  `git-sandbox` unchanged.
- Archive the change in the Archive step of `implement-spec`.
