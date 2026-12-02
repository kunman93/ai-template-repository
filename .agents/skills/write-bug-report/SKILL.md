---
name: write-bug-report
description: 'Write and create a bug report (GitHub issue) from the issue form .github/ISSUE_TEMPLATE/bug_report.yml. Use whenever the user asks to create, write, or draft a bug report or bug issue.'
---

# Write a Bug Report

Every bug report is created from the form `.github/ISSUE_TEMPLATE/bug_report.yml`. Read it first; it is the source of truth for fields, labels, title prefix, and required fields. `gh issue create --template` only reads Markdown (`.md`) templates, not issue forms (`.yml`), so build the body by hand to match what the form renders.

## Body format

One `### <field label>` section per form field, in form order, separated by blank lines:

```markdown
### What happened?

What you see (the actual behavior).

### Steps to reproduce

1. Go to '...'
2. Enter '...'
3. See error

### Expected

How it should behave after the fix.

### Proposed fix

The suspected root cause and how to fix it.

### Environment

Version 1.2.3 on Ubuntu 24.04

### Relevant log output

<pasted logs in a shell code block>
```

- Fill the required fields of the form (currently `What happened?` and `Steps to reproduce`) always. If `bug_report.yml` changed, follow it over the example above.
- Fill `Expected` only with the behavior the user stated for after the fix; keep it separate from `What happened?`. Never guess it; otherwise write `_No response_`.
- Fill `Proposed fix` only with a cause or fix the user gave. Never guess one; otherwise write `_No response_`.
- For an empty optional field, keep the heading and write `_No response_`, as GitHub does for forms. For empty logs, write `_No response_` as plain text, not in a code block.
- Render non-empty `Relevant log output` as a fenced `shell` code block, because the form sets `render: shell`.
- Make the steps reproducible with the exact input data and the order of steps, so a failing test can be written from them.
- Report one bug per issue.

## Create

1. Draft the title (short; use the form's `title` prefix) and the body, and show them to the user.
2. Wait for approval, then create the issue with the labels from the form:

   ```sh
   gh issue create --title "<title>" --label "<labels from bug_report.yml>" --body-file - <<'EOF'
   <body>
   EOF
   ```

   The body goes in on stdin, so nothing is written to disk.
3. Report the issue URL.

Do not create bug reports as free-form issues.
