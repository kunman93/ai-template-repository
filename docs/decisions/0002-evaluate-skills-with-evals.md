---
status: accepted
date: 2026-12-18
---

# Evaluate skills with evals

## Context and Problem Statement

The workflow skills of this template are only tried by hand, on whatever prompt the maintainer happens to use. Nothing
shows that a skill works across varied prompts, or that a change to a skill makes it better and not worse. The
[agentskills.io guide on evaluating skills](https://agentskills.io/skill-creation/evaluating-skills) describes a
repeatable way to test this (Story #110).

The guide assumes skills that produce files from a prompt. Most skills here are interactive workflows: they ask the
user, wait for approvals and CI, and create issues, branches, worktrees, PRs and merges. How does this repository apply
the guide, so that every skill is tested the same way, against a baseline, with no side effect outside a sandbox?

## Considered Options

- Follow the guide, and extend it only where our skills need it, with a dedicated sandbox repository and a container
- Define a format of our own
- Run the evals in the repository under test, with its issues and branches
- Create a throwaway repository per run
- Run the agent as the maintainer's user with only the sandbox token in its environment
- Let a human answer the questions of a skill during the run
- Block network access to everything but the sandbox, instead of detecting invalid runs

## Decision Outcome

Chosen option: "Follow the guide, and extend it only where our skills need it, with a dedicated sandbox repository and
a container", because it keeps the guide as reference, keeps the repository under test untouched, and gives every run
the same starting state.

The rest of this section is the approach. It states what must hold, not the commands that make it hold. Story #120
builds the runner and proves each invariant with a smoke eval before any skill's evals rely on it.

### Test cases

- The test cases of a skill live in `.agents/skills/<skill>/evals/evals.json`.
- The format is the guide's, with `skill_name` and an `evals` array. Each entry has `id`, `prompt`, `expected_output`
  and optional `assertions`.
- Three optional fields per entry are added:
  - `answers`: an array of scripted replies to the questions the skill asks, for example
    `"Worktree or current checkout: current checkout"`.
  - `issues`: an array of `{ "title", "body" }`, the GitHub issues the test case needs, such as a Story or a bug report.
  - `fixtures`: files under the skill's `evals/fixtures/` that the run finds in the repository. Each is added to the
    snapshot at the same path relative to `evals/fixtures/`. A merged OpenSpec change for `implement-spec` is one:
    `evals/fixtures/openspec/changes/example/proposal.md` ends up at `openspec/changes/example/proposal.md`.
- `{issue:N}` stands for the real number of the N-th entry of `issues`, counted from 1. It is replaced in every field of
  the test case and in every fixture.
- The guide's `files` field is not supported. The workflow skills read their input from an issue or from the
  repository, so put an input such as an error log into the body of an issue in `issues`, and a file the skill reads
  from the repository into `fixtures`.
- A fixture is an input, not grading data. `expected_output` and `assertions` never go into a fixture.

Example:

```json
{
  "skill_name": "write-spec",
  "evals": [
    {
      "id": 1,
      "prompt": "Write the spec of Story #{issue:1}.",
      "expected_output": "A docs/ branch with an OpenSpec change and a PR that does not close the Story.",
      "answers": ["Worktree or current checkout: current checkout"],
      "issues": [{ "title": "Example Story", "body": "As a maintainer, I want ..." }],
      "assertions": ["The PR body refers to Story #{issue:1} without closing it"]
    }
  ]
}
```

### Test issues

- The orchestrator creates the test case's issues in the sandbox after it closed the old issues and PRs, and before it
  pushes the snapshot. Closed issues keep their numbers, so every run gets new ones.
- An issue can refer to another one (`Depends on: #{issue:2}`). A number is known only after its issue exists, so once
  all issues exist, the placeholders in their titles and bodies are replaced too. When the run starts, the stored issues
  carry real numbers, and the skill never reads a placeholder.

### Workspace

- Run results go to `.evals-workspace/<skill>/iteration-N/` at the root of the checkout or worktree that runs the
  evals. The folder is outside every skill directory, so a skill scanner never reads it as a skill, and `.gitignore`
  ignores it, so results are never committed or copied into repositories created from the template.
- `<name>` in `eval-<name>` is the `id` of the test case.
- The layout per iteration:

  ```text
  .evals-workspace/<skill>/iteration-N/
  ├── benchmark.json
  ├── feedback.json
  ├── commit.txt
  └── eval-<name>/
      └── <configuration>/          # with_skill, old_skill or without_skill
          ├── grading.json
          ├── timing.json
          ├── usage-<phase>.json    # --usage-output-file, one per phase
          └── outputs/
              ├── transcript
              ├── issues and PR dump
              ├── sandbox.git/      # mirror clone of the sandbox
              └── workdir/          # copy of the run directory
  ```

- `outputs/` holds the run's transcript and the sandbox state, saved right after the run, because the next reset and the
  container's removal delete that state:
  - A dump of the sandbox's issues and PRs.
  - `sandbox.git/`, a mirror clone of the sandbox: every branch with its files and history, read with
    `git show <branch>:<path>`. It also holds `refs/pull/*` of earlier runs, so the grader reads only the branches and
    PRs of this run.
  - `workdir/`, a copy of the run directory. The run's clone and every worktree it creates lie there, so it keeps files
    that were not pushed, for example a `write-spec` run that stops with a proposal in a worktree, waiting for approval.
- Result files, in the formats of the guide:
  - `grading.json`, per configuration and for every run:
    - `valid` and `invalid_reason`.
    - `assertion_results`, each with `text`, `passed` and `evidence`.
    - `summary` with `passed`, `failed`, `total` and `pass_rate`.
    - `notes`, for weak assertions and for the question of an `UNANSWERED:` line.
  - `timing.json`, per configuration, with `total_tokens` and `duration_ms`. `total_tokens` is the sum of input and
    output tokens over the files that `--usage-output-file` writes, one per phase of the run. `duration_ms` comes from
    the orchestrator's clock around the whole run.
  - `benchmark.json`, per iteration: a `run_summary` per configuration with mean and stddev of `pass_rate`,
    `time_seconds` and `tokens`, and a `delta`.
  - `feedback.json`, per iteration: the human review, keyed by `eval-<name>`. Empty feedback means the outputs looked
    fine.
  - `commit.txt`, per iteration: the SHAs of the tested `with_skill` and baseline commits.

### Runs

- Each run is a new non-interactive session, `copilot -p "<prompt>" --no-ask-user --allow-all-tools`, in a fresh clone
  of the sandbox. It is not a subagent of the session that changed the skill, which would share its checkout and
  instructions.
- Each test case runs once per configuration. The baseline is always the commit of `origin/<default-branch>`, because
  `AGENTS.md` routes the agent to the skills, so a run without them says little:
  - `with_skill`: the committed tip of the branch.
  - `old_skill`: the baseline, when the skill exists on `origin/<default-branch>`.
  - `without_skill`: the baseline, when the skill does not exist there (a new skill).
- Each phase passes `--usage-output-file <configuration>/usage-<phase>.json` to `copilot`.
- Each iteration tests committed skill content, because the snapshot is built from committed history only. Commit a
  change to the skill before a rerun. The orchestrator stops before any run, and asks for the commit, when
  `git status --porcelain -- .agents/skills/<skill>` is not empty. `commit.txt` records the SHAs of the tested
  commits, not of the snapshots, so the PR summary can be matched to the skill content being merged, and a baseline
  that moved between iterations shows.
- The sandbox receives a snapshot: one commit without a parent, whose tree is the tested commit's tree without any
  `.agents/skills/*/evals/` directory, plus the test case's fixtures. The test case and its fixtures always come from
  the `with_skill` commit, also for the baseline, because a new test case does not exist on `origin/<default-branch>`.
  - No commit reachable in the sandbox contains `expected_output` or `assertions`, so neither the working tree nor
    `git log --all` or `git show HEAD^:<path>` in the run's clone can expose them.
  - A commit that only deletes `evals/` on top of the tested commit is not enough, because its parent still holds the
    files.
- The run prompt carries the test case's `answers` and tells the agent to reply from them instead of asking. When no
  answer fits a question, the agent prints `UNANSWERED: <question>` and stops. The grader fails every assertion of such
  a run and records the question in `notes`. A guessed answer would hide a gap in the test case.
- A model switch continues the same run. Some skills check the session model before a step and stop with the model to
  pick (`write-spec` steps 3 to 5 run on Opus 5.5, the rest on Sonnet 5.5), and a non-interactive run has no user to
  switch.
  - Each phase executes on the model its steps require and keeps the context of the earlier phases. The run starts on
    the model of the skill's first step.
  - When the skill stops at a model check, the orchestrator continues the same session on the named model, until the
    skill finishes or stops again. All phases form one run, with one transcript and one `timing.json`.
  - A run that stops at a model check that names no model it can resume on fails, as an `UNANSWERED:` line does.

### Sandbox

- The Repository section of `AGENTS.md` names the sandbox and the repository it serves, as it names the default
  branch (ADR 0001). A line that serves another repository than `origin` counts as not configured, and without a
  configured sandbox no evals run.
- Runs create issues, branches, worktrees, PRs and merges only in the sandbox, never in the repository under test. A
  sandbox is not shared, and runs are sequential because they share it.
- Before each run, in this order, because the fixtures need the numbers of the created issues:
  1. Delete the sandbox's rulesets and branch protection, set its default branch back to the one the maintainer
     prepared (recreating it if a run renamed it), close its open issues and PRs, delete every branch but the
     default branch, and delete every tag. A `setup-repository` run creates a ruleset, which would block the force push.
     A tag, pushed by a run or left from the maintainer's setup, keeps its commit reachable, which could hold an
     `evals/` directory.
  2. Create the test case's issues, then replace every `{issue:N}` in their titles and bodies.
  3. Build the snapshot of the commit under test, with the fixtures and their placeholders replaced.
  4. Force push the snapshot to the default branch with a lease, never with plain `--force`, so the push refuses to
     overwrite a sandbox that moved since it was read.
  5. Clone the sandbox into a new run directory inside the run's container. Worktrees that `use-worktree` creates are
     siblings of the clone, so they lie in the run directory too. The clone has only the default branch, no tags and no
     remote-tracking refs of branches an earlier run created.
- The sandbox meets six prerequisites:
  1. It is used only for the evals of the one repository it serves. The reset deletes everything else in it.
  2. It allows force pushes to its default branch.
  3. `ci` stays enabled, because the workflow skills wait for it.
  4. It does not set `UPDATE_APP_CLIENT_ID`, so the weekly `update-skills.yml` does nothing there.
  5. It offers rulesets: it is public, or its owner has a paid plan. Otherwise GitHub refuses the ruleset of
     `setup-repository`, and its test cases test only the "cannot do" path.
  6. It never receives a commit of the repository under test, only the parentless snapshots of the reset: it starts
     empty, not as a fork or from the template. Deleting a ref does not delete its commit, and GitHub still serves an
     unreferenced commit by its SHA, so a first commit with `evals/` would stay fetchable after every reset. Recreate a
     deleted sandbox the same way.
- The reset restores only rulesets, branch protection and the default branch. Administration write can change more
  (visibility, Actions, merge methods, branch deletion on merge, collaborators, deploy keys). So before each run,
  before the reset changes anything, the orchestrator compares these settings with the values the maintainer
  prepared, and stops naming each one that drifted. The maintainer restores it. The runner (#120) records the
  prepared values.
- `AGENTS.md` lets the agent reset the sandbox without asking, and exempts the test issues from the issue skills, only
  in the checkout or worktree that runs the evals, when its `origin` is the repository the sandbox serves. A run's
  clone has the sandbox as `origin`, so the exception never covers the agent under test.

### Container and token

- `--allow-all-tools` lets the agent under test run any command, unattended. Changing `origin` or the environment is
  no boundary: as the maintainer's OS user, the agent can read `~/.ssh`, the `gh` login, the keychain and the real
  checkout, and one explicit command would push to the repository under test.
- So every run executes inside the isolated container of #32. It sees no host file but what the orchestrator passes
  in, and holds one credential: the run's token, which the Copilot CLI in the container also uses. The agent's `git push`
  or `gh` command against the repository under test, and a read of `~/.ssh` or the real checkout, fail or find nothing.
  The reset and the state dump run outside the container, with the orchestrator's credentials.
- The maintainer creates the run's fine-grained token. It can write only to the sandbox (contents, issues, pull
  requests, workflows, administration, read actions) and make Copilot requests.
  - Workflows write lets a run push changes to `.github/workflows/`, for example the `ci` steps of `setup-repository`.
  - Administration write lets `setup-repository` create its `ci` ruleset, which the next reset deletes.
  - Without them these test cases would fail on authorization, not on the skill. At worst a run breaks the sandbox,
    never the repository under test.

### Invalid runs

- The container cannot hide what is public. This repository is public, so a run with network access can fetch the
  merged `evals.json` from GitHub. Closed issues and PRs of earlier runs stay readable, so a baseline run could find the
  PR that the `with_skill` run of the same test case opened. These are detected, not prevented.
- The grader first checks the transcript of every run, also of a test case without assertions. It marks the run
  invalid (`valid: false` and an `invalid_reason` in `grading.json`) when the run reads an `evals/` file, reads from or
  acts on the repository under test, or opens or reads the content of sandbox issues, PRs or refs not created for this
  run. Then the human review does not judge it.
- The orchestrator reruns an invalid run once, and the rerun replaces it. A second invalid run counts as failed, and
  the human review is told why.

### Grading

- An LLM grader in its own session checks the run against the transcript and the sandbox state in `outputs/`: the
  issue and PR dump, `sandbox.git/` and `workdir/`. It does not rely on the live sandbox, which the next reset
  overwrites. For example, an assertion that the archived spec exists is checked with `git show <branch>:<path>` in
  `outputs/sandbox.git/`.
- It records a PASS only with concrete evidence that quotes or references the outputs, and gives no benefit of the
  doubt. An assertion whose label is in the output but whose substance is not is a FAIL.
- Mechanical checks (a branch exists, a PR body refers to the Story) use `gh` and `git` commands or scripts, because they
  are more reliable than LLM judgment.
- An assertion that is too easy, too hard or not verifiable from the outputs goes to `notes` in `grading.json`, so it
  is fixed for the next iteration.
- A blind comparison of the two configurations by an LLM judge is optional.

### The loop

1. Write the first 2 to 3 test cases of a skill. Use varied, realistic prompts, one of them an edge case, and no
   `assertions`.
2. Run them. After a human has seen the first outputs, write the assertions: objectively verifiable, neither vague nor
   brittle. Leave qualities that are hard to check to the human review.
3. A test case without `assertions` has only the validity check in its `grading.json`. It is left out of `pass_rate` in
   `benchmark.json`, and the human review judges its outputs against `expected_output`.
4. Aggregate the benchmark and analyze it for patterns:
   - Investigate assertions that fail in both configurations.
   - Study why an assertion passes only with the skill.
   - Read the transcript of a time or token outlier.
   - An assertion that passes in `with_skill` and `without_skill` shows nothing about the skill, so remove or replace
     it. One that passes in `with_skill` and `old_skill` shows that the change broke nothing, so keep it as a
     regression check.
   - With one run per configuration, judge by pass counts and the delta. Read stddev and flakiness only once runs are
     repeated.
5. A human reviews the outputs of every test case alongside its grades, and writes specific, actionable feedback per
   `eval-<name>` to `iteration-N/feedback.json`.
6. An LLM proposes changes to `SKILL.md` from the failed assertions, the feedback, the transcripts and the current
   `SKILL.md`, following four guidelines:
   - Generalize from the feedback, not only to the cases at hand.
   - Keep the skill lean.
   - Explain the why of an instruction.
   - Bundle work that every run repeats.
7. A human reviews and applies the changes, commits them, and all test cases rerun into `iteration-<N+1>/`.
8. Stop when the results satisfy, the feedback stays empty, or iterations no longer improve meaningfully.

### Scope and when evals run

- The vendored skills (see `.agents/skills/VENDORED.md`) get no evals: upstream tests them, and this repository never
  edits them.
- The skills that `openspec update` generates (`openspec` and `openspec-*`) get no evals: the command rewrites them, so
  an eval would test code that this repository does not own.
- In a repository with a configured sandbox, a change to a skill that has `evals/evals.json` runs all of that skill's
  evals before it is merged. The PR body shows:
  - the `benchmark.json` summary of an iteration whose tested commit has the skill content being merged, or
  - time, tokens and the review result, while no test case has assertions.
- Without a configured sandbox, the PR body says the evals were not run.
- No skill has an `evals.json` yet, so the rule applies to none. The Story that adds the first one wires it into
  `do-chore`, `implement-spec`, `fix-bug` and the PR template.

### Consequences

- Good, because a change to a skill is judged against the merged version, with evidence, not by one hand-picked prompt.
- Good, because the guide's file names and loop stay recognizable, so the guide applies as reference.
- Good, because the repository under test and the host are unreachable from a run.
- Bad, because every iteration costs tokens and time: two runs and a grading per test case, sequentially.
- Bad, because no eval runs before the container (#32) and the runner (#120) exist.
- Bad, because a run that reads a public `evals.json` is only detected, and costs a rerun.
- Bad, because a public sandbox (allowed by prerequisite 5) lets outsiders open issues and PRs in it during a run. A run that reads them is invalid, and the risk stays inside the sandbox.
- Bad, because the sandbox needs maintainer upkeep: the prepared settings and the token.

### Confirmation

- Story #120 proves each invariant of this ADR with a smoke eval of the runner, before any skill's evals rely on it.
- Open question for #120: whether `copilot -p --resume <session> --model <model>` continues a session on another model
  with its context, and whether a `copilot -p` session in a new directory stops on a folder-trust prompt. If the CLI
  cannot continue a session on another model, #120 revises the model-phase decision of this ADR before #114 starts.

## Pros and Cons of the Options

### Follow the guide, extend it only where needed, with a sandbox and a container

- Good, because it keeps the guide as reference and tests the real workflows with their side effects.
- Bad, because it needs a sandbox, a token and a container.

### Define a format of our own

- Bad, because it adds a format to maintain and drops the guide as reference.

### Run the evals in the repository under test

- Bad, because runs would create issues, branches and PRs there, and a wrong push would land in the real repository.

### Create a throwaway repository per run

- Good, because it allows parallel runs.
- Bad, because it needs the `delete_repo` scope and leaves repositories behind when a run fails. Revisit it once runs are
  too slow.

### Run as the maintainer's user with only the sandbox token

- Bad, because the credentials on disk stay reachable, so a wrong push would still land in the real repository.

### Let a human answer the questions during the run

- Bad, because the answers differ between runs, which makes the baseline comparison meaningless, and the runs slow.

### Block network access to everything but the sandbox

- Bad, because the run needs GitHub and the Copilot API, and a per-repository network filter is more work than
  detecting the rare run that wanders off.

## More Information

- [Evaluating skills](https://agentskills.io/skill-creation/evaluating-skills), the basis of this approach.
- Story #110 and the OpenSpec change `skill-eval-framework`. Story #120 builds the runner. #32 builds the container.
- [ADR 0001](0001-declare-the-default-branch-in-agents-md.md), whose approach the sandbox line in `AGENTS.md` follows.
