# Proposal

Story: #110

## Why

The workflow skills of this template are only tried by hand, on whatever prompt the maintainer happens to use. Nothing
shows that a skill works across varied prompts, or that a change to a skill makes it better and not worse. The
[agentskills.io guide on evaluating skills](https://agentskills.io/skill-creation/evaluating-skills) describes a
repeatable way to test this. This change records how the repository applies that guide, so every skill is tested the
same way.

## What Changes

- New ADR `docs/decisions/0002-evaluate-skills-with-evals.md` (status `accepted`). It records:
  - **Test cases:** `evals/evals.json` inside each skill directory, in the format of the guide without its `files`
    field, and with three added fields:
    - `answers`: scripted replies to the questions the skill asks.
    - `issues`: GitHub issues the test case needs, created in the sandbox before the run and referred to as `{issue:N}`.
      Placeholders are also replaced in the stored titles and bodies of the created issues.
    - `fixtures`: files under `evals/fixtures/` that the run finds in the repository, such as a merged OpenSpec change
      for `implement-spec`.
  - **Workspace:** run results go to `.evals-workspace/<skill>/iteration-N/` at the root of the checkout or worktree
    that runs them. The folder is outside every skill directory and is gitignored.
  - **Runs:** each run is a new non-interactive session (`copilot -p --no-ask-user`) in a fresh clone of the sandbox.
    - It runs on the branch commit (`with_skill`) and on the `origin/<default-branch>` commit as the baseline
      (`old_skill`, or `without_skill` for a new skill).
    - The sandbox gets a parentless snapshot without `evals/` directories, so no reachable commit exposes the grading
      criteria.
    - The run executes in the isolated container of #32, holding only a token for the sandbox.
    - A run that reads its grading criteria, the repository under test or sandbox state of another run is marked invalid
      and rerun once, because a public repository and closed sandbox state cannot be hidden.
    - When the skill stops at a model check, the same session continues on the named model.
    - A question without a scripted answer makes the agent print `UNANSWERED: <question>` and stop, which fails the run.
  - **Result files:** the `grading.json`, `timing.json`, `benchmark.json` and `feedback.json` formats of the guide, with
    where each is written and where the timing data comes from. `outputs/` holds the transcript and the sandbox state
    (an issue and PR dump, a mirror clone of the sandbox and a copy of the run directory with its worktrees), and
    `iteration-N/commit.txt` the SHAs of the tested `with_skill` and baseline commits. An iteration stops when the skill
    has uncommitted changes.
  - **The loop of the guide:** test cases start without assertions, which are written after the first run. Grading needs
    quoted evidence. Each benchmark is analyzed for patterns, judged by pass counts and the delta while each
    configuration runs once, and assertions that pass against `old_skill` stay as regression checks. A human reviews
    each iteration, and the skill is improved iteration by iteration until a stop condition holds.
  - **Side effects:** issues, branches, worktrees, PRs and merges happen only in the sandbox named in `AGENTS.md`, a
    repository used for nothing else. The ADR states the order of the reset, six prerequisites, the run's token and the
    settings check before each run.
  - **When:** a change to a skill that has `evals/evals.json` runs its evals before it is merged, and the PR body shows
    the `benchmark.json` summary of an iteration on the skill content being merged. Without a configured sandbox, the PR
    body says the evals were not run.
  - **Out of scope:** the vendored skills and the skills that `openspec update` generates (`openspec` and `openspec-*`).
- `AGENTS.md`:
  - The Repository section names the sandbox and the repository it serves
    (`kunman93/ai-template-repository-eval-sandbox` for `kunman93/ai-template-repository`). A line that serves another
    repository than `origin` counts as not configured.
  - An exception lets the agent reset that sandbox without asking (delete rulesets and branch protection, set the
    default branch back, a force push with a lease, close issues and PRs, delete branches and tags, create and edit
    the test case's issues, start and remove the run's container), only in the checkout or worktree that runs the evals, when its
    `origin` is the repository it serves, never to the agent under test.
  - The test issues that the orchestrator creates in the sandbox are exempt from the rule that Stories and bug reports
    are created only with `write-story` and `write-bug-report`.
- `.gitignore` ignores `.evals-workspace/`.
- No `evals.json` is written for any skill yet, and no eval runner is added. Story #120 builds the runner and proves the
  invariants of the ADR. It depends on #32, the container.

## Capabilities

### New Capabilities

- `skill-evals`: how the skills of this repository are evaluated. It covers the test case file, test issues, the
  workspace, fixtures, the run setup, model phases, the container, invalid runs, the result formats, writing assertions,
  grading, analysis, human review, the iteration loop, the sandbox and its permission, scope, and when evals must run.

### Modified Capabilities

None.

## Impact

- New file `docs/decisions/0002-evaluate-skills-with-evals.md`.
- `AGENTS.md`: the Repository section and the Git Workflow section.
- `.gitignore` gets one entry.
- No skill, agent, workflow or CI file changes.
- The maintainer creates the empty repository `kunman93/ai-template-repository-eval-sandbox` (not a fork or from the
  template) before the implementation.
