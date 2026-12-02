# Coding Agent Instructions

Read the [README.md](README.md) to understand what the repo is about.

---

## Working Style

- Address the user as "Wannabe Unicorn".
- Be direct, concise, and honest. Call out bad ideas plainly.
- If something's unclear, ask the user instead of guessing. Never assume.
- Prefix every message that needs the user's action or decision with 🙋, and use 🙋 for nothing else.
- Each subagent named here prefixes every message it sends with its emoji: 🔍 for `reviewer`.
- Ask for permission before modifying anything outside the repository.

---

## Repository

- Default branch: `main`

`<default-branch>` in any skill or agent file stands for the branch named here. The branch filters of
`.github/workflows/ci.yml` name it too and must match; they cannot read this file.

---

## Commands

Fill in the commands of this repository. While a command is not configured, say so instead of running it.

- Install: _not configured_
- Build: _not configured_
- Test: _not configured_
- Lint/format: _not configured_

---

## Git Workflow

All work happens on feature branches. The default branch is read-only: inspect it, but never commit to it, rebase it, or modify it in any way.
The one exception is the fast-forward-only update of the local default branch after a merge, in the Merge procedure of
the `finish-work` skill (`git merge --ff-only origin/<default-branch>`).

### Feature branches

- Name branches `feature/<branch-name-based-on-issue>` (use `feature/<change-name>` for a merged spec, `docs/<change-name>-spec` for a Story's spec, `fix/<...>` for bug fixes, `chore/<...>` for maintenance).
- Commit with the `.agents/skills/git-commit` skill. Make atomic commits: one logical change per commit.
- On a branch that belongs to an issue (`docs/`, `feature/` and `fix/`), end every commit message with the trailer
  `Refs: #<issue>` (one trailer per issue), in the same final trailer block as `Co-authored-by`, with no blank line
  between them (otherwise git
  does not read it as a trailer). The Create PR and Finalize history procedures of the `finish-work` skill verify it.
- Pushing the feature branch is allowed. This and the `finish-work` procedures below are the explicit request for the
  pushes that the `git-commit` skill otherwise forbids.
- Rewrite and force push your own feature branch only in the Create PR, Finalize history and Merge procedures of the
  `finish-work` skill, always with `git push --force-with-lease --force-if-includes`. That skill is the explicit
  request for the history changes (such as `git rebase`, `git commit --amend` and `git reset --hard`) and force pushes
  that the `git-commit` skill requires.
- Delete a feature branch only after its PR has been merged (see the Merge section of the `finish-work` skill).

**Never**:

- Push to, rebase, or rewrite the default branch
- Force push with plain `--force`
- Force push outside the `finish-work` procedures named above

---

## Engineering Principles

Apply to everyone who writes code or config here: the main session and every custom agent.

**Priority rule:** KISS and YAGNI win ties. Prefer the simplest solution that meets the acceptance criteria, prefer deletion over addition, and choose boring over clever. Apply a principle below only when it makes the code simpler to change, test or read, and you can say how in one sentence. Otherwise leave it out: no speculative abstraction, no pattern for its own sake.

### Code level

- Follow the conventions already present in the code over introducing new ones.
- Clean Code: intention-revealing names, small focused functions, no dead code. Do not add comments to config/source files that merely restate what is already obvious from the element or identifier name. Only comment when it conveys non-obvious rationale or context.
- DRY with the rule of three: tolerate duplication until the third occurrence. The wrong abstraction costs more than duplication.
- Prefer immutability and pure functions.
- Fail fast: validate at the boundaries and never swallow errors.

### Design level

- SOLID, pragmatically. Single responsibility and dependency inversion pay off most. Apply the others when they fit.
- Composition over inheritance.
- Law of Demeter: do not reach through objects.
- Use a design pattern only for a recurring problem you already have, never pre-emptively.

### Architecture level

- Separation of concerns: functional core, imperative shell. Keep domain logic pure and free of UI, I/O and framework code. Dependencies point inward.
- Full Onion or Hexagonal layering (ports and adapters) only once there is a real backend or several adapters to justify it.

### Quality level

- TDD, and prove behavior with executable validation before declaring work done. Test behavior, not implementation, and keep the test pyramid: many unit tests, few end-to-end tests.
  Do not write tests that are fragile and bring no value: no assertions on a transient intermediate state (for example
  a blink phase or an opacity of exactly 0 or 1 mid-loop) and no fixed waits to reach a state:
  poll for it instead. A fixed window is allowed only to prove that something does not change, and must be a named
  constant. Leave the detail of such transient behavior to a unit test of its config or to manual review.
  Prefer fewer tests that each catch a real regression over many that raise coverage.
  Before keeping any new test, check three things, and delete the test if one fails:
  1. It fails when the behavior it names breaks. Break the production code on purpose (flip a condition, drop a
     guard) and see it fail. A test that still passes proves nothing.
  2. It asserts an outcome a user or caller can observe, not how the code is wired: no assertions that a prop or
     object is passed through, that a mock was called, or on call counts, pixel diffs, or magic numbers.
  3. It passes every time: run it at least 10 times and under load. Fix the
     cause of a failure; never dismiss it as flakiness.
- Boy Scout rule, limited to code you are already touching.
- Minimal dependencies: justify every new package.
- Secure by default: never introduce secrets, tokens, or credentials into the repository, sanitize input, use least privilege.

Language- and framework-specific readings of these principles live in skills that a repository adds under `.agents/skills`.

---

## Implementation Workflow

Load the matching skill before starting any work, and follow it:

- A Story issue, when the user asks for `implement-story` or for the spec and code in one PR: `implement-story` (`feature/` branch).
- The spec of a Story, when the user asks for it or for `write-spec`: `write-spec` (`docs/` branch).
- Any other request to work on a Story: first run `git fetch origin <default-branch>` and
  `git grep -l "^Story: #<n>$" origin/<default-branch> -- 'openspec/changes/*/proposal.md' ':!openspec/changes/archive'`.
  - One match (an unarchived merged spec): `implement-spec` (`feature/` branch) with that change.
  - Several matches: ask the user which change to implement.
  - No match: `write-spec` (`docs/` branch), which writes the spec and ends at its merge.
- A merged spec the user names to implement (an OpenSpec change that `write-spec` merged into the default branch): `implement-spec` (`feature/` branch).
- A bug report: `fix-bug` (`fix/` branch).
- Maintenance the user explicitly asked for: `do-chore` (`chore/` branch).
- Applying the project-specific Setup of a repository created from the template (default branch, Commands, `ci` steps, security link, stack skills, `ci` ruleset): `setup-repository` (`chore/setup-repository` branch).

When a workflow creates its branch, ask the user with the `ask_user` tool whether to run it in a git worktree or
in the current checkout, and run it where the user chose. Ask once. When resuming a branch, use the checkout where it
is already checked out (`git worktree list` shows it).

- Worktree: in place of the step that creates the branch, run
  `git worktree add -b <branch> ../<main-checkout-directory>-<branch-with-slashes-as-dashes> origin/<default-branch>`.
  Fetch `origin/<default-branch>` first. Choosing a worktree is the permission for creating it outside the repository.
- Run every command, file read and file edit, and every subagent (such as `reviewer`), in the worktree directory:
  use paths under it and name it in each subagent prompt. Never edit the main checkout.
- After the PR is merged, run these from the main checkout, in this order:
  1. The fast-forward step of the Merge procedure of the `finish-work` skill.
  2. `git worktree remove <path>`. If it refuses, ask the user; never use `--force` on your own.
  3. `git branch -d <branch>`. If it refuses, ask the user.
- Remove a worktree without a merged PR only when the user explicitly abandons the workflow. Never use
  `git branch -D` on your own: ask first, and name the commits of the branch that are not on `origin`.

Before starting any of these workflows, also sync the local OpenSpec CLI with the version recorded in `.openspec-version`
(in repositories with automatic updates enabled, CI rewrites it with the latest CLI). Do not do this for a chore that updates OpenSpec; that chore must also rewrite `.openspec-version`
with `openspec --version > .openspec-version`.

1. Run `git fetch origin <default-branch>`.
2. Read the version from `origin/<default-branch>`, not from the working tree, which can be out of date:
   `git show origin/<default-branch>:.openspec-version`.
3. Skip the rest if any of these is true:
   - `.openspec-version` does not exist on `origin/<default-branch>`.
   - The fetch fails or `origin/<default-branch>` does not exist.
   - The CLI is not installed.
4. Compare the version with `openspec --version`. If it is a plain `x.y.z` version that differs, run
   `npm install --global --ignore-scripts @fission-ai/openspec@<version>`.
   - Do this without asking. It is the one exception to the rule above on modifying anything outside the repository.
   - If the install fails, tell the user and continue. Do not retry with elevated rights.

Stories and bug reports are created only with the `write-story` and `write-bug-report` skills, never as free-form issues.

---

## Documentation

- Use progressive disclosure. Start with the smallest relevant doc set.
- Follow the markdown conventions as stated in the [Markdown Guide](https://www.markdownguide.org/).
- Write steps and rules as short numbered or bulleted lists, not long single-paragraph sentence chains.
- Do not create a `.md` file that merely restates or describes an existing
  config/source file. The original file is the documentation; only add prose docs
  when they convey information not already evident from the file itself.
- Record a significant decision that outlives a single change and is costly to reverse (stack, architecture,
  cross-cutting conventions) as an ADR in [docs/decisions](docs/decisions/), following its README. Choices that only
  concern one change stay in that change's OpenSpec `design.md`.
