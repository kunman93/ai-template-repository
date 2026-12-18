# Design

## Context

- The skills under test are mostly interactive workflow skills. They ask the user with `ask_user`, wait for approvals
  and CI, and create issues, branches, worktrees, PRs and merges.
- The agentskills.io guide assumes skills that produce files from a prompt. It says nothing about interaction or side
  effects on remote repositories.
- `docs/decisions/` holds ADRs 0000 and 0001. The next free number is 0002.
- `kunman93/git-sandbox` is a private repository that the maintainer uses for experiments (see ADR 0001). The reset
  would destroy them, so the evals get a new, dedicated sandbox: `kunman93/ai-template-repository-eval-sandbox`. The
  maintainer creates it before the implementation.
- The Copilot CLI runs a prompt non-interactively with `copilot -p`. `--no-ask-user` removes the `ask_user` tool.
  `--usage-output-file <file>` writes the session's token usage as JSON, also for `-p` runs.

## Goals / Non-Goals

**Goals:**

- One ADR that a contributor can follow to write and run evals for any in-scope skill without asking further questions.

**Non-Goals:**

- `evals.json` files for any skill. They come in later Stories, one skill at a time.
- The eval runner (reset, snapshot, issue and fixture setup, run, grading). Story #120 builds it and proves the
  invariants this ADR states. The ADR records what must hold, not the commands that make it hold, because those are only
  trustworthy once they run.
- A CI job for evals.
- Wiring the "evals before merge" rule into `do-chore`, `implement-spec`, `fix-bug` or the PR template. The rule only
  starts to apply once a skill has evals, so the Story that adds the first `evals.json` adds this.
- Asking for the sandbox in `setup-repository` or in the README's setup steps. A repository created from the template
  gets this repository's sandbox line, which names `kunman93/ai-template-repository` as the repository it serves. That
  line counts as not configured there, so it is harmless until a later change adds the step.

## Decisions

### Follow the guide and extend it only where our skills need it

- The ADR keeps the guide's file names, fields and layout, so the guide still applies as reference.
- It also keeps the guide's whole loop, not only running and grading: test cases start without assertions, grading needs
  quoted evidence, each benchmark is analyzed for patterns, a human reviews each iteration in `feedback.json`, and the
  skill is improved iteration by iteration until a stop condition holds.
- The additions and departures (the `answers`, `issues` and `fixtures` fields, no `files` field, the `UNANSWERED:` line,
  the snapshot without `evals/`, model phases, the sandbox, the container, invalid runs, `commit.txt` and the merge
  rule) each have a reason below.
- Alternative: a format of our own. Rejected, because it adds a format to maintain and drops the guide as reference.

### Scripted answers and the `UNANSWERED:` line

- `answers` is an array of strings, for example `"Worktree or current checkout: current checkout"`. The run prompt
  passes them on and tells the agent to reply from them instead of asking.
- The run uses `--no-ask-user`, so the agent cannot block on the question form. When no answer fits, the prompt tells it
  to print `UNANSWERED: <question>` and stop. The line is easy to find in the transcript, and the grader fails the run.
  A guessed answer would hide a gap in the test case.
- Alternative: a human answers during the run. Rejected, because the answers differ between runs, which makes the
  baseline comparison meaningless and the runs slow.

### Test issues with `{issue:N}` placeholders

- Workflow skills start from an issue (a Story or a bug report). The guide's `files` are local input files, so issues
  get their own field: `issues`, an array of `{ "title", "body" }`.
- The orchestrator creates them after closing the old issues and PRs, and before it pushes the snapshot (see the order
  below). Closed issues keep their numbers, so every run gets new ones. `{issue:N}` is replaced with the real number of
  the N-th created issue in every field of the test case, so the run's prompt and answers and the grader's assertions
  agree.
- Issues can refer to each other (a Story body with `Depends on: #{issue:2}`), and a number is known only after its
  issue exists. So the placeholders in the titles and bodies of the created issues are replaced once all of them exist,
  and before the run starts. The skill never reads a placeholder.

### Fixtures for repository state a skill reads

- Some skills read state from the default branch, not from an issue. `implement-spec` needs a merged, unarchived
  OpenSpec change whose `proposal.md` says `Story: #<n>` for the sandbox Story.
- `fixtures` lists files under the skill's `evals/fixtures/`. Each is added to the snapshot (see below) at the same path
  relative to `evals/fixtures/`, for example `evals/fixtures/openspec/changes/example/proposal.md` at
  `openspec/changes/example/proposal.md`, with every `{issue:N}` replaced.
- Fixtures are inputs, not grading data, so they may be visible to the run. `expected_output` and `assertions` never go
  into a fixture.
- Alternative: let the run prompt create the state first. Rejected, because that tests the setup, not the skill, and the
  agent may do it differently each run.

### Workspace in a gitignored `.evals-workspace/`

- The guide puts `<skill>-workspace/` next to the skill directory. Under `.agents/skills/` that directory could be read
  as a skill, and `gh skill` would see it. So the workspace moves to the root of the checkout or worktree that runs the
  evals, as `.evals-workspace/<skill>/iteration-N/`.
- Results are large, specific to one run and stale after each iteration. In a template they would also be copied into
  every new repository. So they are gitignored. The PR body carries the evidence: the `benchmark.json` summary.
- The run's sandbox clone is not in the workspace: it lives inside the run's container (see below), and only the outputs
  are copied into the workspace.
- Alternatives: committed results (rejected for the reasons above). A results directory outside the repository
  (rejected, because results belong to the checkout that runs the evals, and nothing else needs to see them).

### Baseline: always the `origin/<default-branch>` commit

- A run without a workflow skill means little, because `AGENTS.md` routes the agent to the skills. The useful question
  for a change is whether the branch is better than what is merged.
- So the baseline is always the commit of `origin/<default-branch>`. It is called `old_skill` when the skill exists
  there and `without_skill` when it does not. One mechanism serves both, and no copy of the skill is needed.
- Alternative for a new skill: the branch commit with the skill directory removed. Rejected, because `AGENTS.md` on the
  branch may route to the removed skill, which tests a broken state.

### Hide the grading criteria from the run

- The sandbox receives a snapshot: one commit without a parent, whose tree is the tested commit's tree without any
  `.agents/skills/*/evals/` directory, plus the test case's fixtures. The test case and its fixtures always come from
  the `with_skill` commit, also for the baseline, because a new test case does not exist on `origin/<default-branch>`.
  No commit reachable in the sandbox contains `expected_output` or `assertions`, so neither the working tree nor
  `git log` or `git show` of the run's clone can expose them.
- A commit that only deletes `evals/` on top of the tested commit is not enough: `git show HEAD^:<path>` would still
  read the eval file.
- The snapshot is built from committed history only, so each iteration tests the committed tip of the branch. Changes
  are committed before a rerun, and the orchestrator stops when `git status --porcelain -- .agents/skills/<skill>` is
  not empty. The SHAs of the tested `with_skill` and baseline commits (not of the snapshots) go to
  `iteration-N/commit.txt`, so the PR summary can be matched to the skill content being merged, and a baseline that
  moved between iterations shows.
- The guide's `files` field is not supported. The workflow skills read their input from an issue or from the repository,
  so a test case puts an input such as a log into an issue body, and a file the skill reads from the repository into
  `fixtures`. A third, path-less input mechanism would serve no skill here.
- Otherwise the agent could read `expected_output` and `assertions`, and the branch (with evals) and the baseline (often
  without) would differ for a reason other than the skill.

### One fixed sandbox repository, reset before each run

- The Repository section of `AGENTS.md` names the sandbox and the repository it serves, as it names the default branch
  (ADR 0001): `kunman93/ai-template-repository-eval-sandbox` for `kunman93/ai-template-repository`. When the line serves
  another repository than `origin`, or no sandbox is named, no evals run.
- Before each run, in this order, because the fixtures need the numbers of the created issues:
  1. Delete the sandbox's rulesets and branch protection, set its default branch back to the one the maintainer prepared
     (recreating it if a run renamed it), close its open issues and PRs, delete every branch but the default branch, and
     delete every tag. A `setup-repository` run creates a ruleset, which would block the force push. No skill changes
     the default branch on GitHub, so setting it back only defends against a run that does. A tag, pushed by a run or
     left from the maintainer's setup, keeps its commit reachable, which could hold an `evals/` directory.
  2. Create the test case's issues, then replace every `{issue:N}` in their titles and bodies.
  3. Build the snapshot of the commit under test, with the fixtures and their placeholders replaced.
  4. Force push the snapshot to the default branch with a lease, never with plain `--force`, so the push refuses to
     overwrite a sandbox that moved since it was read.
  5. Clone the sandbox into a new run directory inside the run's container. Worktrees that `use-worktree` creates are
     siblings of the clone, so they lie in the run directory too. The clone has only the default branch, no tags and no
     remote-tracking refs of branches an earlier run created.
- The exact commands are part of the runner (#120).
- The run starts with `copilot -p "<prompt>" --no-ask-user --allow-all-tools` in the clone. The transcript goes to
  `<configuration>/outputs/`.
- Prerequisites of the sandbox:
  - It is used only for the evals of the one repository it serves. The reset deletes everything else in it, and two
    repositories sharing it would wipe each other's runs.
  - It allows force pushes to its default branch.
  - `ci` stays enabled, because the workflow skills wait for it.
  - It does not set `UPDATE_APP_CLIENT_ID`, so the weekly `update-skills.yml` does nothing there.
  - It offers rulesets: it is public, or its owner has a paid plan. Otherwise GitHub refuses the ruleset of
    `setup-repository`, and its test cases test only the "cannot do" path.
  - It never receives a commit of the repository under test, only the parentless snapshots of the reset: it starts
    empty, not as a fork or from the template. Deleting a ref does not delete its commit, and GitHub still serves an unreferenced commit by its SHA, so a
    first commit with `evals/` would stay fetchable after every reset.
- Administration write can change more than the reset restores (visibility, Actions, merge methods, branch deletion on
  merge, collaborators, deploy keys). A drifted setting would fail every later run for a reason other than the skill. So
  before each run, before step 1 of the reset and without changing anything, the orchestrator compares these settings
  with the values the maintainer prepared, and stops naming each one that drifted. The maintainer restores it; the
  orchestrator does not guess.
- Runs are sequential, because they share one sandbox.
- Alternative: a throwaway repository per run (`gh repo create --template`), deleted after grading. Rejected for now,
  because it needs the `delete_repo` scope and leaves repositories behind when a run fails. It allows parallel runs, so
  it is the option to revisit once runs are too slow.

### The run executes in an isolated container

- `--allow-all-tools` lets the agent under test run any command, unattended. Changing `origin` or the environment is not
  a boundary: as the maintainer's OS user, the agent can still read `~/.ssh`, the `gh` login, the keychain and the real
  checkout, and one explicit command would push to the repository under test.
- So every run executes inside the isolated container of #32. It sees no file of the host but what the orchestrator
  passes in, and it holds one credential: a fine-grained token that can write only to the sandbox (contents, issues,
  pull requests, workflows, administration, read actions), which the Copilot CLI in the container also uses. The reset
  and the state dump run outside, with the orchestrator's credentials.
- Workflows write lets a run push changes to `.github/workflows/` (for example the `ci` steps of `setup-repository`),
  and administration write lets `setup-repository` create its `ci` ruleset. Without them these test cases would fail on
  authorization, not on the skill. At worst a run breaks the sandbox, never the repository under test.
- Alternative: run as the maintainer's user with only the sandbox token in the environment. Rejected, because the
  credentials on disk stay reachable, so a wrong push would still land in the real repository.

### A run that reads what it should not see is invalid

- The container cannot hide what is public. This repository is public, so a run with network access can fetch the merged
  `evals.json` from GitHub.
- The reset closes issues and PRs, but closed ones stay readable. A baseline run could find the PR that the `with_skill`
  run of the same test case opened, and copy its result.
- So the grader first checks the transcript of every run, also one without assertions. A run that reads an `evals/`
  file, reads from or acts on the repository under test, or opens or reads the content of sandbox issues, PRs or refs
  not created for this run is marked invalid (`valid: false` and `invalid_reason` in `grading.json`). The orchestrator
  reruns it once, and the rerun replaces it. A second invalid run counts as failed, and the human review is told why.
- Alternative: block network access to anything but the sandbox. Rejected for now, because the run needs GitHub and the
  Copilot API, and a per-repository network filter is more work than detecting the rare run that wanders off.

### A model switch is a new phase of the same run

- The workflow skills check the session model before a step, and stop with the model to pick when it does not match
  (`write-spec` steps 3 to 5 run on Opus 5.5, the rest on Sonnet 5.5). A non-interactive run has no user to switch.
- So each phase of a run executes on the model its steps require, and keeps the context of the earlier phases. The run
  starts on the model of the skill's first step. When the skill stops at a model check, the orchestrator continues the
  same session on the named model. All phases together are one run, with one transcript and one `timing.json`.
- A run that stops at a model check that names no model it can resume on fails, as an `UNANSWERED:` line does.
- Alternative: limit evals to single-model skills. Rejected, because `write-spec` is a core workflow and Story #114
  evaluates it.

### An `AGENTS.md` exception for the reset

- The reset breaks two rules of `AGENTS.md`: no force push outside `finish-work`, and ask before modifying anything
  outside the repository (the sandbox and the run's container).
- An explicit exception keeps those rules intact everywhere else. It covers only the sandbox named in the Repository
  section, and only in the checkout or worktree of the repository under test that runs the evals, when its `origin` is
  the repository that sandbox serves. So a copied line grants nothing, and the agent under test, which works in a run's
  clone whose `origin` is the sandbox, is never covered. The push always has a lease, never plain `--force`.
- Alternative: ask the user before each reset. Rejected, because one iteration has two resets per test case.

### Clean context and timing

- Each run is a new session in the sandbox clone, not a subagent of the session that changed the skill. A subagent would
  share the parent's checkout and instructions.
- Each phase writes its token usage with `--usage-output-file` to its own file in `<configuration>/`. `timing.json`
  takes `total_tokens` as the sum of input and output tokens over all phases, and `duration_ms` from the orchestrator's
  clock around the whole run.

### Grading

- An LLM grader in its own session first checks that the run is valid (see above), then checks each assertion against
  the run's outputs: the transcript and the sandbox state saved in `outputs/` right after the run, before the container
  is removed: a dump of the issues and PRs, a mirror clone of the sandbox in `sandbox.git/` (every branch with its files
  and history, read with `git show <branch>:<path>`) and a copy of the run directory in `workdir/` (the clone and its
  worktrees, also the files that were not pushed). The mirror also holds `refs/pull/*` of earlier runs, so the grader
  reads only the branches and the PRs of this run. The next reset and the container's removal delete that state. It
  writes `grading.json` with quoted evidence, in the guide's `assertion_results` and `summary` keys, and records weak
  assertions in `notes`.
- Mechanical checks (a branch exists, a PR body refers to the Story) use `gh` and `git` commands, because they are more
  reliable than LLM judgment.

### Analysis of single runs against an old-skill baseline

- Each configuration runs once, as the guide's early iterations do. The guide says stddev means something only with
  several runs per test case, so results are judged by pass counts and the delta. Repeated runs can come later.
- The guide removes assertions that pass in both configurations because the model manages them without the skill. That
  holds only against `without_skill`. Against `old_skill` such an assertion shows the change broke nothing, so it is
  kept as a regression check.

### Scope

- Vendored skills are tested upstream and never edited here. The generated `openspec` and `openspec-*` skills are
  rewritten by `openspec update`. Evals for either would test code that this repository does not own.

## Risks / Trade-offs

- [A run's agent acts on the real repository or the host] → The run executes in the container of #32 with only a sandbox
  token, so it can reach neither the host's files nor a credential for another repository.
- [A run with administration write breaks or deletes the sandbox] → It cannot reach the repository under test. The reset
  restores rulesets, branch protection and the default branch; the settings check stops the next run on drift in the
  checked settings, and a deleted sandbox is created again by the maintainer.
- [No eval can run before #32 is done] → Accepted. #120 depends on #32, and #32 is raised to High.
- [A run reads the public `evals.json`] → Not prevented, only detected: the grader marks the run invalid.
- [The invariants are only written down] → The runner (#120) proves each with a smoke eval before any skill's evals rely
  on it.
- [A repository created from the template keeps this repository's sandbox line] → The line names the repository it
  serves, so it counts as not configured there, and the exception does not apply. Adding the step to `setup-repository`
  is a later change.
- [Interactive runs are slow and cost tokens] → Start with 2 to 3 test cases per skill, as the guide advises. The timing
  data shows the cost.
- [The merge rule is only written in the ADR until the workflows enforce it] → It applies to no skill yet. The Story
  that adds the first `evals.json` wires it in (see Non-Goals).
- [The CLI's `usage.json` layout changes] → Only `timing.json` depends on it. The ADR names the source, not a field
  path.

## Open Questions

- Whether `copilot -p --resume <session> --model <model>` continues a session on another model with its context, and
  whether a `copilot -p` session in a new directory stops on a folder-trust prompt. The runner (#120) checks both first.
  If the CLI cannot continue a session on another model, #120 revises the model-phase decision of this ADR before #114
  starts.
