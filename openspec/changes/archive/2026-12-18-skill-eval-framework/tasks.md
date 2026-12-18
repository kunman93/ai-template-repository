# Tasks

## 1. Ignore the eval workspace

- [x] 1.1 Add `.evals-workspace/` to `.gitignore` and verify that
  `git check-ignore .evals-workspace/write-spec/iteration-1/benchmark.json` prints the path

## 2. Name the sandbox and allow its reset in AGENTS.md

- [x] 2.1 Verify with `gh repo view kunman93/ai-template-repository-eval-sandbox` that the sandbox exists. If it does
  not, ask the user to create it (empty, not a fork or from the template, public or on a paid plan, used only for
  evals) and wait. Task 2.4 checks that it is empty
- [x] 2.2 In the Repository section of `AGENTS.md`, name the eval sandbox `kunman93/ai-template-repository-eval-sandbox`
  for `kunman93/ai-template-repository`, with a link to ADR 0002 and the rules that a repository without a sandbox marks
  it `_not configured_` and that a line serving another repository than `origin` counts as not configured. Verify
  against the scenarios "Agent looks for the sandbox" and "The sandbox line was copied from the template"
- [x] 2.3 In the Git Workflow section of `AGENTS.md`, add the exception for the sandbox reset (delete rulesets and
  branch protection, set the default branch back, a force push with a lease, close issues and PRs, delete other
  branches and tags, create and edit the test case's issues, start and remove the run's container), limited to the named sandbox
  and to the checkout or worktree that runs the evals, when its `origin` is the repository it serves and never to the
  agent under test, and reference it from the rule on modifying anything outside the repository in Working Style. Also
  exempt the eval test issues in the sandbox from the rule that Stories and bug reports are created only with
  `write-story` and `write-bug-report`. Verify against the scenarios "Agent resets the sandbox", "The orchestrator
  creates a test Story", "A repository created from the template keeps the sandbox line" and "The agent under test meets
  the exception"

- [x] 2.4 Verify with `gh repo view kunman93/ai-template-repository-eval-sandbox --json isEmpty,isFork,templateRepository`
  that the sandbox is empty, not a fork and not created from a template. If it is not, ask the user to recreate it and
  wait

## 3. Write the ADR

- [x] 3.1 Copy `docs/decisions/adr-template.md` to `docs/decisions/0002-evaluate-skills-with-evals.md`. Fill it in with
  status `accepted`, a link to the agentskills.io guide, the considered options and the decision outcome from
  `design.md`, and delete the optional sections that are not needed. Verify against the scenario "Reader looks for the
  eval approach"
- [x] 3.2 In the ADR, describe `.agents/skills/<skill>/evals/evals.json` with the fields of the guide, the `answers` and
  `issues` fields, the `fixtures` field, and that `files` is not supported, with a short example that uses `{issue:1}`
  in its prompt and an assertion. Verify against the scenarios "Writing test cases", "A test case needs an input file",
  "A test case needs a Story", "A test issue refers to another test issue" and "A test case of implement-spec needs a
  merged spec"
- [x] 3.3 In the ADR, describe the workspace layout `.evals-workspace/<skill>/iteration-N/eval-<name>/<configuration>/`,
  the contents of `outputs/` (transcript, issue and PR dump, `sandbox.git/` and `workdir/`), and the formats and
  locations of `grading.json` (with `notes`), `timing.json`, `benchmark.json`, `feedback.json` and `commit.txt`, with
  the source of the timing data. Verify against the scenarios "Reader looks for the workspace layout", "Reader looks for
  the result formats", "Reader looks for the source of the timing data", "Grading after the sandbox was reset", "An
  assertion checks a file the run merged" and "A run stops with a proposal in a worktree"
- [x] 3.4 In the ADR, describe the runs: `copilot -p` with `--no-ask-user` in a fresh sandbox clone, the commit of each
  configuration (the committed tip of the branch and the baseline, both recorded in `commit.txt`, and the stop on
  uncommitted skill changes), the parentless snapshot without `evals/` directories, scripted answers, the `UNANSWERED:`
  line and model phases. Verify against the scenarios "Evaluating a changed skill", "Evaluating a new skill", "Rerunning
  after editing SKILL.md", "The skill has uncommitted changes", "Skill asks a question without a scripted answer", "The
  agent searches the sandbox clone", "The agent searches the sandbox history" and "write-spec switches to Opus 5.5"
- [x] 3.5 In the ADR, describe the sandbox: that `AGENTS.md` names it, the order of the reset, the lease on the reset
  push, the run in the container of #32 with only the sandbox token, invalid runs, the six prerequisites, the settings
  check before each run and the run's token with the reason for its workflows and administration permissions. Leave the
  commands to the runner (#120). Verify against the scenarios "A workflow skill runs in an eval", "The run's clone has
  no state of an earlier run", "A tag keeps an old commit reachable", "A fixture refers to a test issue", "The agent under test pushes to the repository under
  test", "The agent under test reads the host", "The agent fetches the public evals.json", "The agent reads a PR of an
  earlier run", "A test case without assertions reads its expected output", "Preparing a sandbox", "Recreating the sandbox", "A run disabled
  Actions in the sandbox" and "A test case pushes a workflow file or creates a ruleset"
- [x] 3.6 In the ADR, describe the out-of-scope skills with the reason, and the rule to run evals before merging a skill
  change, with the summary of an iteration on the skill content being merged, the summary while no test case has
  assertions, and the case without a configured sandbox. Verify against the scenarios "Reader checks which skills get
  evals", "Changing a skill with evals" and "Changing a skill in a repository without a configured sandbox"
- [x] 3.7 In the ADR, describe the loop of the guide: the first 2 to 3 test cases without assertions, writing assertions
  after the first run, the grading principles, the pattern analysis of the benchmark (regression checks against
  `old_skill`, pass counts and delta for single runs), the human review in `feedback.json`, and the iteration loop with
  its four guidelines and three stop conditions. Verify against the scenarios "Writing the first test cases of a skill",
  "Judging a test case that has no assertions yet", "An assertion is met only in name", "The grader meets a weak
  assertion", "An assertion passes with the skill and without it", "An assertion passes with the skill and with the old
  skill", "Reading the benchmark of single runs", "Recording review feedback" and "Deciding whether to run another
  iteration"
- [x] 3.8 Verify that the ADR follows the Markdown Guide (headings and lists surrounded by blank lines, one list
  delimiter) and that `openspec validate --all --strict` passes
