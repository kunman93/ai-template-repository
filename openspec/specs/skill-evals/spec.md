# skill-evals Specification

## Purpose

Defines how the skills of this repository are evaluated, so that every skill is tested the same way, against a baseline,
with no side effects outside a sandbox repository.

## Requirements

### Requirement: The eval approach is recorded in an ADR

`docs/decisions/0002-evaluate-skills-with-evals.md` SHALL record the eval approach of this repository with status
`accepted`, the options considered and the reasons for the choice. It SHALL link to the agentskills.io guide on
evaluating skills as the basis of the approach.

#### Scenario: Reader looks for the eval approach

- **WHEN** a reader opens `docs/decisions/0002-evaluate-skills-with-evals.md`
- **THEN** it has status `accepted`, links to `https://agentskills.io/skill-creation/evaluating-skills`, and lists the
  options considered and why the approach was chosen

### Requirement: Test cases live in evals/evals.json of each skill

The ADR SHALL state that the test cases of a skill live in `evals/evals.json` inside the skill directory, in the format
of the guide (`skill_name`, and `evals` entries with `id`, `prompt`, `expected_output` and optional `assertions`). It
adds three optional fields per entry: `answers`, `issues` and `fixtures`. The guide's `files` field is not supported.

#### Scenario: Writing test cases

- **WHEN** a contributor reads the ADR to add test cases to a skill
- **THEN** it names `.agents/skills/<skill>/evals/evals.json`, the fields of the guide, and the `answers`, `issues` and
  `fixtures` fields with their purpose

#### Scenario: A test case needs an input file

- **WHEN** a contributor reads the ADR to give a test case an input such as an error log
- **THEN** it says `files` is not supported, because the workflow skills read their input from an issue or the
  repository, and to put the input into the body of an issue in `issues`, or a file the skill reads from the repository
  into `fixtures`

### Requirement: Test issues are created in the sandbox before each run

The ADR SHALL state that `issues` lists the GitHub issues a test case needs, each with a title and a body. After the
sandbox's old issues and PRs are closed and before the snapshot is pushed, the orchestrator creates them in the sandbox
and replaces each `{issue:N}` (the N-th entry, counted from 1) in every field of the test case with the number of the
created issue. Once all issues exist, it SHALL also replace every `{issue:N}` in their titles and bodies, before the run
starts.

#### Scenario: A test case needs a Story

- **WHEN** a test case of `write-spec` lists a Story in `issues` and its prompt says `{issue:1}`
- **THEN** the ADR says the Story is created in the sandbox after the old issues and PRs are closed, and the run's
  prompt and the assertions the grader checks carry its real number

#### Scenario: A test issue refers to another test issue

- **WHEN** the body of the first entry in `issues` says `Depends on: #{issue:2}`
- **THEN** the ADR says that, when the run starts, the stored body of the created issue carries the real number of the
  second issue, not the placeholder

### Requirement: Fixtures provide the repository state a skill reads

The ADR SHALL state that `fixtures` lists files under the skill's `evals/fixtures/`. Each is added to the snapshot
pushed to the sandbox at the same path relative to `evals/fixtures/`, with every `{issue:N}` replaced. A fixture never
holds `expected_output` or `assertions`.

#### Scenario: A test case of implement-spec needs a merged spec

- **WHEN** a test case of `implement-spec` lists a Story in `issues` and the fixture
  `evals/fixtures/openspec/changes/example/proposal.md` with the line `Story: #{issue:1}`
- **THEN** the ADR says the sandbox's default branch has `openspec/changes/example/proposal.md` with the real number of
  the created Story when the run starts

### Requirement: Results go to a gitignored workspace outside the skill directories

The ADR SHALL state that run results are written to `.evals-workspace/<skill>/iteration-N/` at the root of the checkout
or worktree that runs the evals, with one `eval-<name>/` directory per test case and one subdirectory per configuration.
`.gitignore` SHALL ignore `.evals-workspace/`, so results are never committed.

#### Scenario: Results are not committed

- **WHEN** a file is created under `.evals-workspace/`
- **THEN** `git check-ignore` reports it as ignored

#### Scenario: Reader looks for the workspace layout

- **WHEN** a reader reads the ADR
- **THEN** it shows the layout `.evals-workspace/<skill>/iteration-N/eval-<name>/<configuration>/` and says that the
  workspace is outside every skill directory

### Requirement: Each run starts in a clean context against a baseline

The ADR SHALL state that each run is a new non-interactive agent session (`copilot -p` with `--no-ask-user`) in a fresh
clone of the sandbox. Each test case runs once with the skill and once as a baseline. The baseline is always the commit
of `origin/<default-branch>`: `old_skill` when the skill exists there, `without_skill` when it does not.

#### Scenario: Evaluating a changed skill

- **WHEN** a reader reads the ADR to evaluate a change to an existing skill
- **THEN** it says to run each test case on the branch commit and on the `origin/<default-branch>` commit, each in a new
  session, and to save them to `with_skill/` and `old_skill/`

#### Scenario: Evaluating a new skill

- **WHEN** a reader reads the ADR to evaluate a skill that does not exist on `origin/<default-branch>`
- **THEN** it says to use the run on the `origin/<default-branch>` commit as the baseline, saved to `without_skill/`

### Requirement: Questions of the skill are answered from the script

The ADR SHALL state that the run prompt carries the test case's `answers` and tells the agent to reply from them. When
no answer fits a question, the agent prints a line `UNANSWERED: <question>` and stops. The grader fails every assertion
of a run whose transcript has such a line, and records the question in `notes` of `grading.json`.

#### Scenario: Skill asks a question without a scripted answer

- **WHEN** a reader reads the ADR to learn how a run handles a question that `answers` does not cover
- **THEN** it says the agent prints `UNANSWERED: <question>` and stops, and that the grader fails the run

### Requirement: A model switch continues the same run

The ADR SHALL state that each phase of a run executes on the model its steps require and keeps the context of the
earlier phases. When the skill stops at a model check, the orchestrator continues the same session on the named model.
All phases form one run, with one transcript and one `timing.json`. A run that stops at a model check it cannot continue
fails.

#### Scenario: write-spec switches to Opus 5.5

- **WHEN** a run of `write-spec` on Sonnet 5.5 stops at the model check of step 3 and names Opus 5.5
- **THEN** the ADR says the orchestrator resumes the same session on Opus 5.5, and the run continues until the skill
  finishes or stops again

### Requirement: The sandbox holds no grading criteria

The ADR SHALL state that the sandbox receives a snapshot: one commit without a parent, whose tree is the tested commit's
tree without any `.agents/skills/*/evals/` directory, plus the test case's fixtures. The test case and its fixtures
always come from the `with_skill` commit, for both configurations. No commit reachable in the sandbox contains
`expected_output` or `assertions`.

#### Scenario: The agent searches the sandbox clone

- **WHEN** a reader reads the ADR to learn what the sandbox clone of a run contains
- **THEN** it says that no `evals/` directory of any skill is in its working tree

#### Scenario: The agent searches the sandbox history

- **WHEN** the agent under test runs `git log --all` or `git show HEAD^:<path>` in its clone
- **THEN** the ADR's snapshot gives no commit that contains an eval file, because the snapshot has no parent

### Requirement: Result files use the formats of the guide

The ADR SHALL define, per configuration, `grading.json` (`valid` and `invalid_reason`, `assertion_results` with `text`,
`passed` and `evidence`, a `summary` with `passed`, `failed`, `total` and `pass_rate`, and `notes`) for every run, and
`timing.json` (`total_tokens`, `duration_ms`). Per iteration it SHALL define `benchmark.json` (`run_summary` per
configuration with mean and stddev of `pass_rate`, `time_seconds` and `tokens`, and a `delta`), `feedback.json` and
`commit.txt`.

#### Scenario: Reader looks for the result formats

- **WHEN** a reader reads the ADR
- **THEN** it defines the fields of `grading.json`, `timing.json`, `benchmark.json`, `feedback.json` and `commit.txt`,
  and the directory each is written to

#### Scenario: Reader looks for the source of the timing data

- **WHEN** a reader reads the ADR to fill in `timing.json`
- **THEN** it says the tokens are summed over the files that `--usage-output-file` writes per phase, and the duration
  comes from the orchestrator's clock around the whole run

### Requirement: Each iteration tests committed skill content

The ADR SHALL state that each iteration evaluates the committed tip of the branch, because the snapshot is built from
committed history only. Changes to a skill are committed before the rerun, and the orchestrator stops when
`git status --porcelain -- .agents/skills/<skill>` is not empty. The SHAs of both tested commits, `with_skill` and the
baseline, are written to `iteration-N/commit.txt`.

#### Scenario: Rerunning after editing SKILL.md

- **WHEN** a reader reads the ADR to rerun the evals after changing `SKILL.md`
- **THEN** it says to commit the change first, and that `iteration-N/commit.txt` records the `with_skill` and the
  baseline commit that were tested

#### Scenario: The skill has uncommitted changes

- **WHEN** the orchestrator starts an iteration and `git status --porcelain -- .agents/skills/<skill>` is not empty
- **THEN** the ADR says it stops before any run and asks to commit the changes

### Requirement: Each run saves its transcript and the sandbox state

The ADR SHALL state that each configuration's `outputs/` holds the run's transcript and the sandbox state, saved right
after the run, before the next reset and the container's removal delete it: a dump of the sandbox's issues and PRs, a
mirror clone of the sandbox in `outputs/sandbox.git/`, and a copy of the run directory in `outputs/workdir/`. The run's
clone and every worktree the run creates lie in that directory, so the copy keeps the files that were not pushed.

#### Scenario: Grading after the sandbox was reset

- **WHEN** a reader reads the ADR to learn what the grader checks a run against
- **THEN** it names the transcript, the issue and PR dump, `outputs/sandbox.git/` and `outputs/workdir/`

#### Scenario: An assertion checks a file the run merged

- **WHEN** an assertion says the archived spec exists, and a later reset has overwritten the sandbox
- **THEN** the ADR says the grader reads the file from `outputs/sandbox.git/`, and only from the branches and the PRs of
  this run, because the mirror also holds the PR refs of earlier runs

#### Scenario: A run stops with a proposal in a worktree

- **WHEN** a `write-spec` run creates a worktree and stops before the push, waiting for approval
- **THEN** the ADR says the worktree is in the run directory, so its files are in `outputs/workdir/`

### Requirement: Assertions are written after the first run

The ADR SHALL state that a skill's first 2 to 3 test cases have varied, realistic prompts, one of them an edge case, and
no `assertions`. Assertions are added after a human has seen the first outputs, and are objectively verifiable, neither
vague nor brittle. Qualities that are hard to check are left to the human review, which alone judges a test case without
assertions. Such a test case is left out of `pass_rate`.

#### Scenario: Writing the first test cases of a skill

- **WHEN** a contributor reads the ADR to add the first test cases to a skill
- **THEN** it says to start with 2 to 3 varied, realistic prompts including an edge case, without `assertions`, and to
  write the assertions after seeing the first outputs

#### Scenario: Judging a test case that has no assertions yet

- **WHEN** a test case without `assertions` has run
- **THEN** the ADR says its `grading.json` holds only the validity check, it is left out of `pass_rate` in
  `benchmark.json`, and the human review judges its outputs against `expected_output`

### Requirement: Grading follows the principles of the guide

The ADR SHALL state that the grader records a PASS only with concrete evidence that quotes or references the outputs,
and gives no benefit of the doubt. Mechanical checks use `gh` and `git` commands or scripts instead of LLM judgment. The
grader writes assertions that are too easy, too hard or not verifiable from the outputs to `notes` in `grading.json`, so
they are fixed for the next iteration. A blind comparison of the two configurations by an LLM judge is optional.

#### Scenario: An assertion is met only in name

- **WHEN** a reader reads the ADR to grade an assertion whose label is in the output but whose substance is not
- **THEN** it says to record a FAIL, and that every PASS needs quoted evidence

#### Scenario: The grader meets a weak assertion

- **WHEN** a reader reads the ADR to learn what the grader does with an assertion that cannot be checked from the
  outputs
- **THEN** it says the grader records it in `notes` of `grading.json`, so the assertion is fixed for the next iteration

### Requirement: The benchmark of each iteration is analyzed for patterns

The ADR SHALL state that after aggregating, assertions that fail in both configurations are investigated, those that
pass only with the skill are studied for why, and the transcript of a time or token outlier is read. One that passes in
both is removed or replaced against `without_skill`, but kept as a regression check against `old_skill`. With one run
per configuration, results are judged by pass counts and the delta, not by stddev.

#### Scenario: An assertion passes with the skill and without it

- **WHEN** a reader reads the ADR after an iteration in which an assertion passed in `with_skill` and `without_skill`
- **THEN** it says to remove or replace that assertion, because it shows nothing about the skill

#### Scenario: An assertion passes with the skill and with the old skill

- **WHEN** a reader reads the ADR after an iteration in which an assertion passed in `with_skill` and `old_skill`
- **THEN** it says to keep that assertion as a regression check

#### Scenario: Reading the benchmark of single runs

- **WHEN** a reader reads the ADR to interpret a `benchmark.json` with one run per configuration
- **THEN** it says to judge by pass counts and the delta, and to read stddev and flakiness only once runs are repeated

### Requirement: A human reviews each iteration

The ADR SHALL state that a human reviews the outputs of every test case alongside its grades and writes specific,
actionable feedback per `eval-<name>` to `iteration-N/feedback.json`. Empty feedback means the outputs looked fine.

#### Scenario: Recording review feedback

- **WHEN** a reader reads the ADR to record the review of an iteration
- **THEN** it names `iteration-N/feedback.json`, keyed by `eval-<name>`, and says that empty feedback means the test
  case passed the review

### Requirement: Skills are improved in an iteration loop

The ADR SHALL state the loop of the guide: an LLM proposes changes from the failed assertions, the feedback, the
transcripts and the current `SKILL.md` (generalize from feedback, keep the skill lean, explain the why, bundle repeated
work). A human reviews and applies them, and all test cases rerun into `iteration-<N+1>/`. The loop stops when the
results satisfy, the feedback stays empty, or iterations no longer improve meaningfully.

#### Scenario: Deciding whether to run another iteration

- **WHEN** a reader reads the ADR after reviewing an iteration
- **THEN** it describes the next iteration's steps, the four guidelines for proposing changes, and the three stop
  conditions

### Requirement: Side effects are isolated in a sandbox repository

The ADR SHALL state that runs create issues, branches, worktrees, PRs and merges only in the sandbox repository named in
`AGENTS.md`, never in the repository under test, and that the sandbox is reset before each run.

#### Scenario: A workflow skill runs in an eval

- **WHEN** a reader reads the ADR to learn where a run of a workflow skill makes its changes
- **THEN** it points to the sandbox named in `AGENTS.md`, lists the reset in its order, and says that the repository
  under test is never touched

### Requirement: The reset follows a fixed order

The ADR SHALL state the order of the reset. The sandbox's rulesets and branch protection are deleted, its default branch
is set back, its open issues and PRs are closed and its other branches and all its tags deleted, the test case's issues
are created with their placeholders replaced, the snapshot with the fixtures is force pushed to its default branch with
a lease (never plain `--force`), and only then is the run's clone made.

#### Scenario: The run's clone has no state of an earlier run

- **WHEN** a run starts after an earlier run created branches and merged a PR in the sandbox
- **THEN** the ADR's reset gives a run clone that has only the sandbox's default branch, checked out at the snapshot of
  the commit under test, no tags and no remote-tracking refs of deleted branches

#### Scenario: A tag keeps an old commit reachable

- **WHEN** the sandbox has a tag on a commit that contains an `evals/` directory
- **THEN** the ADR's reset deletes the tag before the snapshot is pushed, so no commit reachable in the sandbox holds
  grading data

#### Scenario: A fixture refers to a test issue

- **WHEN** a fixture says `Story: #{issue:1}`
- **THEN** the ADR's order creates the issue before the snapshot is built, so the pushed fixture carries its real number

### Requirement: The run executes in an isolated container

The ADR SHALL state that every run executes inside the isolated container of #32. The container sees no host file but
what the orchestrator passes in, and holds one credential: a token that can write only to the sandbox, which the Copilot
CLI in the container also uses. The reset and the state dump run outside the container, with the orchestrator's
credentials.

#### Scenario: The agent under test pushes to the repository under test

- **WHEN** the agent under test runs `git push` or a `gh` command against the repository under test
- **THEN** the ADR says it fails, because the container holds no credential for that repository and no host credential

#### Scenario: The agent under test reads the host

- **WHEN** the agent under test reads `~/.ssh` or the real checkout
- **THEN** the ADR says the container does not contain them

### Requirement: A run that reads what it should not see is invalid

The ADR SHALL state that the grader first checks the transcript and marks a run invalid (`valid: false` and an
`invalid_reason` in `grading.json`) when it reads an `evals/` file, reads from or acts on the repository under test, or
opens or reads the content of sandbox issues, PRs or refs not created for this run. The orchestrator reruns an invalid
run once; a second invalid run counts as failed, and the human review is told why. The ADR SHALL say why this is
detected, not prevented.

#### Scenario: The agent fetches the public evals.json

- **WHEN** the transcript of a run shows a fetch of `evals.json` from the repository under test on GitHub
- **THEN** the ADR says the grader marks the run invalid, and the orchestrator reruns it once

#### Scenario: The agent reads a PR of an earlier run

- **WHEN** the `old_skill` run lists closed PRs and reads the PR that the `with_skill` run opened
- **THEN** the ADR says the grader marks the run invalid

#### Scenario: A test case without assertions reads its expected output

- **WHEN** a run of a test case without `assertions` reads `evals.json`
- **THEN** the ADR says its `grading.json` records `valid: false`, so the human review does not judge it

### Requirement: AGENTS.md names the sandbox

The Repository section of `AGENTS.md` SHALL name the eval sandbox together with the repository it serves, in this
repository `kunman93/ai-template-repository-eval-sandbox` for `kunman93/ai-template-repository`, or mark it as not
configured. A sandbox line that serves another repository than its `origin` counts as not configured. Without a
configured sandbox no evals run.

#### Scenario: Agent looks for the sandbox

- **WHEN** an agent reads the Repository section of `AGENTS.md` before an eval run
- **THEN** it finds the sandbox repository and the repository it serves, or that none is configured

#### Scenario: The sandbox line was copied from the template

- **WHEN** the Repository section names a sandbox for `kunman93/ai-template-repository` and `origin` is another
  repository
- **THEN** the sandbox counts as not configured and no evals run

### Requirement: The sandbox meets the prerequisites of a run

The ADR SHALL state that the sandbox is used only for the evals of the one repository it serves, allows force pushes to
its default branch, keeps `ci` enabled because the workflow skills wait for it, does not set `UPDATE_APP_CLIENT_ID`, so
`update-skills.yml` does nothing there, offers rulesets (a public sandbox or a paid plan), and never receives a commit of the
repository under test, only the parentless snapshots of the reset (it starts empty, not as a fork or from the template).

#### Scenario: Preparing a sandbox

- **WHEN** a maintainer reads the ADR to prepare a sandbox repository
- **THEN** it lists these six prerequisites and the run's token with its permissions, and says that the reset deletes
  everything else in the sandbox

#### Scenario: Recreating the sandbox

- **WHEN** a maintainer recreates a deleted sandbox
- **THEN** the ADR says to create it empty, not as a fork or from the template, because a commit with `evals/` would stay
  fetchable by its SHA after every reset

### Requirement: The run's token reaches only the sandbox

The ADR SHALL state that the maintainer creates the run's fine-grained token, with write access only to the sandbox
(contents, issues, pull requests, workflows, administration, read actions) and to Copilot requests. Workflows write lets
a run push changes to `.github/workflows/`, and administration write lets `setup-repository` create its ruleset.

#### Scenario: A test case pushes a workflow file or creates a ruleset

- **WHEN** a `setup-repository` run pushes the `ci` steps to `.github/workflows/ci.yml` and creates the `ci` ruleset
- **THEN** the ADR's token allows both in the sandbox, and the next reset deletes the ruleset

### Requirement: A run starts only on the prepared settings

The ADR SHALL state that the reset restores only rulesets, branch protection and the default branch. Before each run,
before the reset changes anything, the orchestrator compares a fixed list of the sandbox's other settings (visibility,
Actions, merge methods, branch deletion on merge, collaborators and deploy keys) with the values the maintainer
prepared, and stops naming each setting that drifted. The runner (#120) records the prepared values.

#### Scenario: A run disabled Actions in the sandbox

- **WHEN** an earlier run disabled Actions in the sandbox
- **THEN** the ADR says the next run does not start, and the orchestrator names Actions as drifted

### Requirement: The agent may reset the sandbox without asking

`AGENTS.md` SHALL allow the agent to reset the named sandbox without asking: force push its default branch with a lease,
delete its rulesets and branch protection, set its default branch back, close its issues and PRs, delete its other
branches and tags, create and edit the test case's issues, and start and remove the run's container. The exception SHALL
apply only in the checkout or worktree that runs the evals, when its `origin` is the repository the sandbox serves.

#### Scenario: Agent resets the sandbox

- **WHEN** an agent reads `AGENTS.md` before resetting the sandbox for an eval run
- **THEN** it finds the exception, that it covers only the sandbox named in the Repository section and the run's
  container, and that the push always has a lease

#### Scenario: A repository created from the template keeps the sandbox line

- **WHEN** an agent works in a checkout or worktree whose `origin` is not the repository the sandbox serves
- **THEN** the exception does not apply, and the agent does not reset the sandbox

#### Scenario: The agent under test meets the exception

- **WHEN** the agent under test reads `AGENTS.md` in a run's clone of the sandbox
- **THEN** the exception does not cover it, because the clone's `origin` is the sandbox, not the repository the sandbox
  serves

### Requirement: Eval test issues need no issue form

`AGENTS.md` SHALL exempt the test issues that the orchestrator creates and edits in the named sandbox from the rule that
Stories and bug reports are created only with `write-story` and `write-bug-report`.

#### Scenario: The orchestrator creates a test Story

- **WHEN** the orchestrator creates a test case's Story in the sandbox with `gh issue create`
- **THEN** `AGENTS.md` allows it without `write-story` and without asking

### Requirement: Vendored and generated skills are out of scope

The ADR SHALL state that the vendored skills (see `.agents/skills/VENDORED.md`) and the skills that `openspec update`
generates (`openspec` and `openspec-*`) get no evals in this repository, and why.

#### Scenario: Reader checks which skills get evals

- **WHEN** a reader reads the ADR
- **THEN** it excludes the vendored and the generated skills and gives the reason

### Requirement: Evals run before a skill change is merged

The ADR SHALL state that, in a repository with a configured sandbox, a change to a skill that has `evals/evals.json`
runs all of that skill's evals before it is merged. The PR body shows the `benchmark.json` summary of an iteration whose
tested commit has the skill content being merged, or time, tokens and the review result while no test case has
assertions. Without a configured sandbox, the PR body says the evals were not run.

#### Scenario: Changing a skill with evals

- **WHEN** a reader reads the ADR before changing a skill that has `evals/evals.json`
- **THEN** it says to run all its evals before the merge and to put the `benchmark.json` summary of an iteration on the
  skill content being merged in the PR body

#### Scenario: Changing a skill in a repository without a configured sandbox

- **WHEN** a reader reads the ADR in a repository that has no configured sandbox
- **THEN** it says the evals are skipped and that the PR body says so
