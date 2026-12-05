# repository-setup Specification

## Purpose
Lets a maintainer apply the project-specific Setup of a repository that adopted the template through a skill that asks
before every change, keeps what is already set and reports what it left to the maintainer.

## Requirements

### Requirement: A skill applies the Setup steps
The repository SHALL provide a workflow skill `setup-repository` under `.agents/skills/` that covers the Setup steps
of `README.md`: the default branch in `AGENTS.md` and `ci.yml`, the Commands of `AGENTS.md`, the `ci` job steps, the
branch ruleset requiring `ci`, the security advisory link and stack skills.

#### Scenario: Freshly created repository
- **WHEN** a maintainer runs `setup-repository` in a repository just created from the template
- **THEN** the skill goes through each of these Setup steps and, for each, proposes a change, reports it as already set,
  or reports that it left the step to the maintainer

### Requirement: The default branch is read, not assumed
The skill SHALL read the repository's actual default branch from GitHub and SHALL treat the Repository section of
`AGENTS.md` and both branch filters of `.github/workflows/ci.yml` as one value. The three places SHALL be one change,
confirmed or declined as a whole.

#### Scenario: Repository on master
- **WHEN** the default branch on GitHub is `master` and `AGENTS.md` and `ci.yml` still name `main`
- **THEN** the skill proposes `master` for the Repository section of `AGENTS.md` and both branch filters of `ci.yml`

#### Scenario: Repository on main
- **WHEN** the default branch on GitHub is `main` and `AGENTS.md` and both `ci.yml` filters name `main`
- **THEN** the skill reports the default branch as already set and changes neither file

### Requirement: Only the template value is replaced by GitHub's default branch
The skill SHALL propose GitHub's branch for all three places only when all three still hold the template value `main`
and GitHub's branch differs. When all three name GitHub's branch, it SHALL report the value as already set. Otherwise
it SHALL change none of them and report the step as not done, naming each place and its value.

#### Scenario: Repository on trunk
- **WHEN** the default branch on GitHub is `trunk` and all three places still name `main`
- **THEN** the skill proposes `trunk` for all three places as one change

#### Scenario: Custom branch already set
- **WHEN** the default branch on GitHub is `develop` and all three places name `develop`
- **THEN** the skill reports the default branch as already set and changes neither file

#### Scenario: All places name another branch
- **WHEN** the default branch on GitHub is `master` and all three places name `develop`
- **THEN** the skill changes neither file and reports the default branch as not done, naming each place and its value

### Requirement: Every change is confirmed
The skill SHALL show each change it proposes, with the current and the proposed value, and SHALL apply it only after
the maintainer confirms it. A declined change SHALL be left unchanged and reported as left to the maintainer.

#### Scenario: Maintainer declines a change
- **WHEN** the skill proposes Commands and the maintainer declines
- **THEN** the Commands section of `AGENTS.md` is unchanged and the final report lists the Commands as not done

### Requirement: Commands and ci steps are proposed from the repository
The skill SHALL propose each unset command from the build and package manifests it finds in the repository, or ask the
maintainer when it finds none, and SHALL propose `ci` job steps that run the confirmed Commands. The `ci` job SHALL keep
its name `ci`.

#### Scenario: Node project
- **WHEN** the repository has a `package.json` with `test` and `lint` scripts and the Commands are not configured
- **THEN** the skill proposes the matching install, test and lint commands and `ci` steps that run them

#### Scenario: No manifest
- **WHEN** the repository has no manifest the skill recognizes
- **THEN** the skill asks the maintainer for the commands instead of inventing them

### Requirement: The ruleset is created only with permission and rights
The skill SHALL require the `ci` check on the default branch through a branch ruleset only when the maintainer has
admin rights on the repository, `ci.yml` has a job named `ci` that runs on pull requests to the default branch (as
`ci.yml` will be after a confirmed default-branch change), and the maintainer confirms it. It SHALL NOT change
existing rulesets. Otherwise it SHALL report the step as not done, with the reason.

#### Scenario: Maintainer without admin rights
- **WHEN** the maintainer has only write access to the repository
- **THEN** the skill creates no ruleset and its final report lists the ruleset step as not done, with the reason

#### Scenario: Ruleset after a confirmed default-branch change
- **WHEN** the default branch on GitHub is `master`, all three places name `main`, the maintainer has admin rights,
  `ci.yml` has a job named `ci`, GitHub returns the rules, no ruleset requires `ci`, and the maintainer confirms the
  default-branch change
- **THEN** the skill offers the ruleset and does not report that `ci` does not run on pull requests to `master`

#### Scenario: No ci job
- **WHEN** the maintainer renamed the job in `ci.yml` to `build`
- **THEN** the skill creates no ruleset and reports that no job named `ci` exists, so requiring `ci` would block every
  pull request

#### Scenario: Ruleset already requires ci
- **WHEN** a ruleset on the default branch already requires the `ci` check
- **THEN** the skill reports the ruleset step as already set and creates no ruleset

### Requirement: Steps not done are reported
The skill SHALL end with a report that lists each Setup step as done, already set, or not done with the reason, and
SHALL list the remaining manual step to describe the project in `README.md`.

#### Scenario: Final report
- **WHEN** the skill has gone through all Setup steps
- **THEN** it reports every Setup step with its outcome and reminds the maintainer to describe the project in
  `README.md`

### Requirement: Adopting the template is documented for new repositories only
`README.md` SHALL describe adopting the template only as: create the repository from the template, run
`setup-repository`, then describe the project. It SHALL describe no other way to get the template's files.

#### Scenario: Maintainer reads how to adopt the template
- **WHEN** a maintainer reads "Adopting the template" in `README.md`
- **THEN** it lists creating the repository from the template, running `setup-repository` and describing the project,
  and no other way to get the template's files

### Requirement: The skill requires the template files
The skill SHALL stop and tell the maintainer that the repository was not created from the template when
`AGENTS.md`, `.github/workflows/ci.yml` or `.github/ISSUE_TEMPLATE/config.yml` is missing, or when `AGENTS.md` has no
Repository or no Commands section. It SHALL NOT add a missing file or section.

#### Scenario: AGENTS.md without a Commands section
- **WHEN** a maintainer runs `setup-repository` and `AGENTS.md` has no Commands section
- **THEN** the skill changes nothing and tells the maintainer that the repository was not created from the template

### Requirement: Only placeholder values are changed
The skill SHALL change only values that still hold the template's placeholder: the default branch `main`, a command
reading `_not configured_`, the placeholder step of the `ci` job, and a security advisory link that does not point to
the current repository. It SHALL NOT overwrite any other value; it reports it as already set. The default branch
follows the requirement "The default branch is read, not assumed".

#### Scenario: Commands already filled in
- **WHEN** the Test command in `AGENTS.md` is already set
- **THEN** the skill leaves it unchanged and reports it as already set

#### Scenario: Run again after Setup
- **WHEN** a maintainer runs the skill again after an earlier Setup was merged
- **THEN** the default branch, Commands, `ci` steps and security link that Setup filled in, and the ruleset it created,
  are reported as already set and left unchanged

### Requirement: Stack skills are added only on request
The skill SHALL ask which stack skills to add, SHALL add only the skills the maintainer names, and SHALL reference each
added skill from `AGENTS.md`. It SHALL NOT change or reference skills that are already under `.agents/skills/`.

#### Scenario: Maintainer names a stack skill
- **WHEN** the maintainer names a stack skill with its GitHub source
- **THEN** the skill installs it under `.agents/skills/` and references it from `AGENTS.md`

#### Scenario: Maintainer names no stack skill
- **WHEN** the maintainer names no stack skill
- **THEN** no file under `.agents/skills/` is added and the final report lists stack skills as not done

#### Scenario: Maintainer names a skill that is already installed
- **WHEN** the maintainer names a stack skill whose directory already exists under `.agents/skills/`
- **THEN** the skill reports it as already set and changes neither `.agents/skills/` nor `AGENTS.md`

### Requirement: The skill runs only on the default branch or chore/setup-repository
The skill SHALL fetch GitHub's default branch and run only on `chore/setup-repository` or on GitHub's default branch
at the tip of its `origin` counterpart. Otherwise it SHALL change nothing, stop and say how to get there. When the
fetch fails, it SHALL report the fetch error, change nothing and stop. A worktree that has `chore/setup-repository`
checked out SHALL decide where the checks run, ahead of the branch checks of the main checkout.

#### Scenario: Fetch fails
- **WHEN** the fetch of GitHub's default branch fails
- **THEN** the skill reports the fetch error, changes nothing and stops

#### Scenario: Setup branch checked out in a worktree
- **WHEN** `git worktree list` shows `chore/setup-repository` checked out in a worktree other than the main checkout
- **THEN** the skill continues in that worktree whatever the branch, the position against `origin` or the uncommitted
  changes of the main checkout, checks for uncommitted changes, reads and changes files there, and does not ask where
  to run

#### Scenario: Run from another branch
- **WHEN** a maintainer runs the skill on a feature branch and no worktree other than the main checkout has
  `chore/setup-repository` checked out
- **THEN** the skill changes nothing, stops and tells the maintainer to switch to the default branch or to
  `chore/setup-repository`

#### Scenario: Local default branch behind origin
- **WHEN** a maintainer runs the skill on the default branch, it is behind its `origin` counterpart, and no worktree
  other than the main checkout has `chore/setup-repository` checked out
- **THEN** the skill changes nothing, stops and tells the maintainer to update the branch from `origin`

#### Scenario: Setup branch already exists
- **WHEN** a maintainer runs the skill on the default branch, `chore/setup-repository` exists locally or on `origin`,
  and no worktree other than the main checkout has it checked out
- **THEN** the skill changes nothing, stops and tells the maintainer to switch to `chore/setup-repository` or delete it

### Requirement: Setup changes go through chore/setup-repository and a reviewed pull request
The skill SHALL commit only on `chore/setup-repository`, created from GitHub's default branch. When that branch has
commits that are not on the default branch, the skill SHALL have the `reviewer` agent review it, open the pull request
and, only after the maintainer's approval, merge it with the `finish-work` skill.

#### Scenario: Repository on master without a setup branch
- **WHEN** the default branch on GitHub is `master`, no `chore/setup-repository` exists and the maintainer confirms a
  change
- **THEN** the skill asks with the `use-worktree` skill whether to run in a worktree or the current checkout, creates
  `chore/setup-repository` from `origin/master` there and commits there

#### Scenario: Rerun on the setup branch
- **WHEN** a maintainer runs the skill on an existing `chore/setup-repository` and confirms a change
- **THEN** the skill commits on `chore/setup-repository` and opens or updates its pull request, without asking where to
  run

#### Scenario: Confirmed changes are written in the chosen checkout
- **WHEN** the maintainer confirms changes, including a stack skill, and then chooses a worktree for
  `chore/setup-repository`
- **THEN** every confirmed change, including the skill install and the trial run of each confirmed command, happens
  in the worktree, and the main checkout is unchanged

#### Scenario: Ruleset after a worktree merge
- **WHEN** the Setup PR from a worktree is merged and the maintainer confirmed the ruleset
- **THEN** the skill removes the worktree with the merge clean-up and then creates the ruleset from the main checkout

#### Scenario: Every confirmed change dropped in step 3
- **WHEN** the maintainer confirms changes in step 2 and drops all of them in step 3, after `chore/setup-repository`
  was created
- **THEN** the skill commits nothing and asks whether to abandon the branch; on yes it removes a worktree it created
  or, in the current checkout, switches back to the default branch, keeps the branch and gives the command to delete
  it, and on no it keeps both and reports where they are; either way it still creates a confirmed ruleset

#### Scenario: Dropped command leaves no ci step
- **WHEN** a confirmed command fails its trial run in step 3 and the maintainer drops it
- **THEN** the `ci` steps the skill writes contain no step for that command

#### Scenario: Nothing to change
- **WHEN** every Setup value is already set and `chore/setup-repository` does not exist or has no commits that are not
  on the default branch
- **THEN** the skill creates no branch, commit or pull request, does not ask where to run and only reports

### Requirement: An unsettled default branch stops Setup
When the default-branch step ends not done, because the places disagree or the maintainer declines, the skill SHALL
make no other change and stop. Its final report SHALL list every other Setup step as not done because the default
branch is unsettled.

#### Scenario: Places disagree
- **WHEN** `AGENTS.md` names `master`, both `ci.yml` filters name `main` and the default branch on GitHub is `master`
- **THEN** the skill changes neither file, reports the default branch as not done, naming each place and its value,
  so the maintainer makes them agree by hand, and stops

#### Scenario: Maintainer declines the default branch
- **WHEN** the skill proposes `master` for the three places and the maintainer declines
- **THEN** all three still name `main`, the skill reports the default branch as not done and stops; every
  other Setup step is reported as not done because the default branch is unsettled

### Requirement: Proposed ci steps keep the OpenSpec validation
The template's `ci` job holds checkout, the `.openspec-version` check, Node setup, the OpenSpec CLI install and
`openspec validate`, followed by the placeholder step. The skill SHALL treat a `ci` job that holds all of these steps and
no other, with the placeholder last, as not configured, recognizing each step by its kind, not by its action version. The proposed `ci`
steps SHALL replace only the placeholder step and SHALL NOT add a second checkout.

#### Scenario: Fresh template ci job
- **WHEN** the `ci` job holds the template's steps with the placeholder step last
- **THEN** the skill reports the `ci` steps as to change and proposes steps that replace only the placeholder step

#### Scenario: Template actions bumped
- **WHEN** the template's `actions/checkout` and `actions/setup-node` were raised to a new major version
- **THEN** the skill still reports the `ci` steps as to change

#### Scenario: Placeholder not last
- **WHEN** the maintainer moved the placeholder step in front of the checkout
- **THEN** the skill reports the `ci` steps as already set and leaves them unchanged

#### Scenario: Stack steps added
- **WHEN** the maintainer confirms the proposed `ci` steps
- **THEN** the `ci` job runs one checkout, the OpenSpec validation and the stack's steps, and has no placeholder step
