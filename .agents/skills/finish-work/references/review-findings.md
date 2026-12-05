# Read review findings

When the user reports the PR review is done, read the findings:

- Review summaries and PR comments: `gh pr view <n> --json reviews,comments`.
- Inline review threads (skip those with `isResolved: true`; if `hasNextPage` is true, tell the user that some threads
  were not read):

  ```bash
  gh api graphql -F owner='{owner}' -F repo='{repo}' -F n=<n> -f query='
    query($owner: String!, $repo: String!, $n: Int!) {
      repository(owner: $owner, name: $repo) {
        pullRequest(number: $n) {
          reviewThreads(first: 100) {
            pageInfo { hasNextPage }
            nodes {
              id isResolved path line
              comments(first: 50) { nodes { body } }
              lastComment: comments(last: 1) { nodes { body } }
            }
          }
        }
      }
    }'
  ```

If there are findings, triage every one before fixing anything. Skip an open thread whose last comment (`lastComment`)
ends with the marker `<!-- agent-triage -->`, ignoring trailing whitespace: the agent already answered it. Triage a
thread again when a comment follows the marker. A thread without the marker whose finding is already fixed on the
branch counts as valid and fixed.

1. Verify each finding against the code, the specs and the repository rules. Reproduce it where feasible (for example
   in a throwaway repo or with a failing test).
2. Tell the user, per finding, whether it is valid, a nitpick or rejected, with a one-line reason. Do not silently
   skip any, except the threads skipped above.
3. Ask the user when you are unsure whether a finding is valid.
4. Fix only the valid findings (the Implement step of the workflow skill in use) and run its Review step again. Then
   push and wait for `ci` as [After the first push](create-pr.md#after-the-first-push) and
   [Wait for CI](create-pr.md#wait-for-ci) describe: fixup commits, no history rewrite, and a check of the PR
   description. If none is valid, there is nothing to fix or push. Run step 5 right after the round's last push,
   before waiting for `ci`. Then tell the user and wait for their next review report.
5. Update the review threads. Handle each thread at most once per round, after the round's last push. When nothing is
   pushed, run this step once the user has made every decision the triage needs. In `write-spec`, a fix that goes
   back through its steps 4 to 6 is pushed at the push of its step 7, where step 6 resumes; step 5 runs after that
   push.
   - Valid and fixed (in this push or already on the branch): resolve the thread. Only after the resolve succeeds,
     reply when the reply adds value, in one or two sentences, and name the short SHA of the commit that contains the fix (usually a fixup
     commit). A reply adds value when the diff at the thread's location does not show the fix by itself:
     - The fix is in another file or place than the thread points to.
     - The fix differs from what the finding suggested.
     - One fix covers several threads, and this thread is not where the change is.
   - Do not reply to a fixed thread whose fix is obvious from the diff at its location.
   - Valid, but the user decides not to fix it in this PR (including a plan revision the user drops); a nitpick; or
     rejected: reply with the same reason you gave the user, in one or two sentences, and leave the thread open. Never resolve it.
   - End every reply with the marker `<!-- agent-triage -->`.
   - If a mutation fails, tell the user which thread and the error, and continue with the other threads. A fixed
     thread whose resolve fails gets no reply.

   Reply (the thread `id` comes from the query; set `BODY` from a quoted heredoc, and pass it with `-f`, so that
   `{repo}`, a leading `@` and quotes stay as written):

   ```bash
   gh api graphql -F id='<thread id>' -f body="$BODY" -f query='
     mutation($id: ID!, $body: String!) {
       addPullRequestReviewThreadReply(input: {pullRequestReviewThreadId: $id, body: $body}) {
         comment { id }
       }
     }'
   ```

   Resolve:

   ```bash
   gh api graphql -F id='<thread id>' -f query='
     mutation($id: ID!) {
       resolveReviewThread(input: {threadId: $id}) { thread { isResolved } }
     }'
   ```

Do not finalize or archive until the user approves.
