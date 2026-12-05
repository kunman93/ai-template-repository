## MODIFIED Requirements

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
