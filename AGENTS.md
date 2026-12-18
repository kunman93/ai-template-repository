# Coding Agent Instructions

Read the [README.md](README.md) to understand what the repo is about.

---

## Working Style

- Address the user as "Wannabe Unicorn".
- Be direct, concise, and honest. Call out bad ideas plainly.
- If something's unclear, ask the user instead of guessing. Never assume.
- Prefix every message that needs the user's action or decision with 🙋, and use 🙋 for nothing else.
- Each subagent named here prefixes every message it sends with its emoji: 🔍 for `reviewer`.
- Ask for permission before modifying anything outside the repository. Three exceptions: the user's choice of a git worktree is the permission to create, edit and remove that worktree (see `use-worktree`), the OpenSpec CLI sync in the Implementation Workflow, and the eval sandbox reset (see Git Workflow).

---

## Repository

- Default branch: `main`

`<default-branch>` in any skill or agent file stands for the branch named here. The branch filters of
`.github/workflows/ci.yml` name it too and must match; they cannot read this file.

- Eval sandbox: `kunman93/ai-template-repository-eval-sandbox`, serving `kunman93/ai-template-repository`

The sandbox is the repository where skill evals make their changes (see
[ADR 0002](docs/decisions/0002-evaluate-skills-with-evals.md)).
A repository without a sandbox marks the line `_not configured_`.
A sandbox line that serves another repository than `origin` counts as not configured. No evals run without a configured sandbox.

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
the `finish-work` skill (`git merge --ff-only origin/<default-branch>`), or in the Clean up of the `use-worktree` skill when
the work ran in a worktree (`git fetch origin <default-branch>:<default-branch>`).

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
- Delete a feature branch only after its PR has been merged (see the Merge procedure of the `finish-work` skill and the Clean up of the `use-worktree` skill).

**Never**:

- Push to, rebase, or rewrite this repository's default branch
- Force push with plain `--force`
- Force push outside the `finish-work` procedures named above and the eval sandbox reset below

### Eval sandbox reset

The agent may reset the eval sandbox named in the Repository section without asking, before each eval run
(see [ADR 0002](docs/decisions/0002-evaluate-skills-with-evals.md)):

- Force push its default branch, always with a lease, never with plain `--force`.
- Delete its rulesets and branch protection, and set its default branch back.
- Close its issues and PRs, and delete its other branches and its tags.
- Create and edit the test case's issues.
- Start and remove the run's container.

The exception holds only when all of these are true:

1. The target is the sandbox named in the Repository section or the run's container, nothing else.
2. The agent works in the checkout or worktree that runs the evals, and its `origin` is the repository the sandbox serves.
3. The agent is not the agent under test. That one works in a clone whose `origin` is the sandbox, so the exception never covers it.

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

- TDD, and prove behavior with executable validation before declaring work done. Keep the test pyramid: many unit tests, few end-to-end tests.
- Test observable behavior, not implementation. Prefer fewer tests that each catch a real regression over many that raise coverage. Keep a new test only if it passes all three checks:
  1. It fails when the behavior it names breaks (break the code on purpose, for example flip a condition or drop a guard, to confirm).
  2. It asserts an outcome a user or caller can observe, not wiring (pass-through, mock calls, call counts) or magic numbers.
  3. It passes every time: run it at least 10 times and under load. Fix the cause of a failure; never dismiss it as flakiness.
- No fragile tests: no assertions on transient intermediate state and no fixed waits. Poll for the state instead. A fixed window is allowed only to prove that something does not change, and must be a named constant. Check transient behavior through a unit test of its config or by manual review.
- Boy Scout rule, limited to code you are already touching.
- Minimal dependencies: justify every new package.
- Secure by default: never introduce secrets, tokens, or credentials into the repository, sanitize input, use least privilege.

Language- and framework-specific readings of these principles live in skills that a repository adds under `.agents/skills`.

---

## Implementation Workflow

Load the matching skill before starting any work, and follow it:

- The spec of a Story, when the user asks for it or for `write-spec`: `write-spec` (`docs/` branch).
- Any other request to work on a Story, including one for the spec and the code in one PR: first run `git fetch origin <default-branch>` and
  `git grep -l "^Story: #<n>$" origin/<default-branch> -- 'openspec/changes/*/proposal.md' ':!openspec/changes/archive'`.
  - One match (an unarchived merged spec): `implement-spec` (`feature/` branch) with that change.
  - Several matches: ask the user which change to implement.
  - No match: `write-spec` (`docs/` branch), which writes the spec and ends at its merge.
- A merged spec the user names to implement (an OpenSpec change that `write-spec` merged into the default branch): `implement-spec` (`feature/` branch).
- A bug report: `fix-bug` (`fix/` branch).
- Maintenance the user explicitly asked for, including a change to an existing requirement that keeps its purpose and adds no new behavior: `do-chore` (`chore/` branch).
- Applying the project-specific Setup of a repository created from the template (default branch, Commands, `ci` steps, security link, stack skills, `ci` ruleset): `setup-repository` (`chore/setup-repository` branch).

Every one of these workflows creates or resumes its branch with the `use-worktree` skill (`.agents/skills/use-worktree`),
which asks whether to run in a git worktree or in the current checkout.

Before starting any of these workflows, sync the local OpenSpec CLI with the version recorded in `.openspec-version`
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
   - Do this without asking. It is an exception to the rule on modifying anything outside the repository (see Working Style).
   - If the install fails, tell the user and continue. Do not retry with elevated rights.

Stories and bug reports are created only with the `write-story` and `write-bug-report` skills, never as free-form issues.
The test issues that the agent running the evals creates and edits in the eval sandbox are exempt, under the conditions of the Eval sandbox reset (see Git Workflow).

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
