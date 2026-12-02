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
            nodes { isResolved path line comments(first: 50) { nodes { body } } }
          }
        }
      }
    }'
  ```

If there are findings, triage every one before fixing anything:

1. Verify each finding against the code, the specs and the repository rules. Reproduce it where feasible (for example
   in a throwaway repo or with a failing test).
2. Tell the user, per finding, whether it is valid, a nitpick or rejected, with a one-line reason. Do not silently
   skip any.
3. Ask the user when you are unsure whether a finding is valid.
4. Fix only the valid findings (the Implement step of the workflow skill in use) and run its Review step again. Then
   push and wait for `ci` as [After the first push](create-pr.md#after-the-first-push) and
   [Wait for CI](create-pr.md#wait-for-ci) describe: fixup commits, no history rewrite, and a check of the PR
   description. If none is valid, skip this. Either way, tell the user and wait for their next review report.

Do not finalize or archive until the user approves.
