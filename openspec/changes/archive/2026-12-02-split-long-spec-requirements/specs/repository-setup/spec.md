## MODIFIED Requirements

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

## ADDED Requirements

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
