# AI template repository

A stack-agnostic template for AI-assisted development. It contains the workflow, not an application, so you can start any repository from it, in any language or framework.

## What is included

- `AGENTS.md`: instructions for coding agents (working style, default branch, commands, git workflow, engineering principles).
- `.agents/skills/`:
  - `write-story`, `write-spec`, `implement-spec`: workflow skills for Stories. A Story goes through `write-spec` (writes only the spec, reviewed and merged on its own) and then `implement-spec` (implements the merged spec, and its PR closes the Story)
  - `write-bug-report`, `fix-bug`: workflow skills for bug reports and bug fixes
  - `do-chore`: a workflow skill for maintenance you explicitly ask for (tooling, config, dependencies, docs, refactoring, changes to an existing requirement that keep its purpose and add no new behavior)
  - `setup-repository`: a workflow skill that applies the project-specific [Setup](#manual-setup) to a repository created from the template: default branch, Commands, `ci` steps, security link, stack skills and the `ci` ruleset. It asks before every change and keeps values that are already set
  - `finish-work`: has the cleaned-up commits checked mechanically and reviewed, creates the PR, finalizes the history (checking the commits again before each push) and merges. You don't call it directly; `write-spec`, `implement-spec`, `fix-bug`, `do-chore` and `setup-repository` use it
  - `use-worktree`: decides where a workflow runs: in a sibling directory of the checkout (a git worktree) or in the current checkout. You don't call it directly, except to abandon a workflow in a worktree; the workflow skills use it
  - `git-commit`: a skill for making atomic commits
- `.github/agents/reviewer.agent.md`: an independent, read-only code reviewer.
- `.github/ISSUE_TEMPLATE/`: issue forms for Stories, bug reports and feature requests.
- `.github/pull_request_template.md`: the pull request template that the agent fills out when it creates a PR.
- `.github/workflows/ci.yml`: a CI skeleton whose job `ci` validates OpenSpec specs and changes with the CLI version in `.openspec-version`.
- `.github/renovate.json`: a monthly Renovate update of the GitHub Actions the workflows use, grouped into one PR, and of the container images of `agent-container/`, grouped into another. The workflows pin third-party actions to a commit SHA, which Renovate keeps current. It needs the [Renovate GitHub App](https://github.com/apps/renovate) installed on the repository.
- `.github/workflows/agent-container.yml`: runs the smoke test of `agent-container/` on Podman and Docker for every PR that changes the container.
- `.github/workflows/update-skills.yml`: weekly skill and OpenSpec updates; it runs only in repositories that set `UPDATE_APP_CLIENT_ID`.
- `agent-container/`: runs Copilot CLI with full permissions in an isolated container, see [Running Copilot in a container](#running-copilot-in-a-container).
- `docs/decisions/`: architecture decision records in the [MADR](https://adr.github.io/madr/) format, with the template for new records.
- `openspec/` and `.agents/skills/openspec-*`: [OpenSpec](https://github.com/Fission-AI/OpenSpec) setup for spec-driven changes.

---

## Prerequisites

- [GitHub Copilot CLI](https://docs.github.com/en/copilot/concepts/agents/about-copilot-cli)
- [GitHub CLI](https://cli.github.com) (`gh`), signed in
- [Git](https://git-scm.com) 2.56 or later, because the `git-commit` skill stages resolved merge conflicts with `git add --resolved`
- [OpenSpec CLI](https://github.com/Fission-AI/OpenSpec). Before a workflow, the agent reinstalls it globally at the version in `.openspec-version` on the default branch if yours differs (see `AGENTS.md`). Repositories pinned to different versions therefore swap the global install back and forth.

---

## Running Copilot in a container

`agent-container/run.sh` starts Copilot CLI with `--allow-all` in a container that mounts no host path and sees no host credential except the one token you pass in. The container clones the repository itself, and your changes leave by `git push`. The boundary and its limits are in [ADR 0003](docs/decisions/0003-run-copilot-in-an-isolated-container.md).

### Prerequisites

- [Podman](https://podman.io) (preferred: rootless, no daemon) or Docker. `run.sh` uses `CONTAINER_ENGINE` if set, else Podman if installed, else Docker.
- A [fine-grained personal access token](https://github.com/settings/personal-access-tokens/new) with the "Copilot Requests" permission, and the repository permissions the work needs (for example Contents read and write to push).
  - "Copilot Requests" appears only when the repository access is "Public repositories". With "Only select repositories" you need a second token, with no repository permission, for Copilot. Copilot reads `GH_TOKEN`, so set it to the token that fits the run.
  - Use a short expiry and the fewest repositories. The agent can read the token and print it.
- No unauthenticated engine API and no cloud metadata endpoint may be reachable from the container's network: the container has open egress.
- A host that needs a proxy to reach GitHub is not supported. `run.sh` clears the proxy settings, so the clone fails.

### Start

Pass the token through the environment. Read it without leaving it in your shell history:

```bash
read -rs GH_TOKEN && export GH_TOKEN
```

1. Interactive: `agent-container/run.sh <owner/repo>`
2. One prompt, non-interactive: `agent-container/run.sh <owner/repo> -- -p "<prompt>"`. Arguments after `--` go to `copilot` after `--allow-all`.
3. A command in the clone instead of Copilot: `agent-container/run.sh --exec <owner/repo> -- git log -1`
4. Keep the container for more phases: `agent-container/run.sh --keep <name> <owner/repo> -- -p "<prompt>"`, then `agent-container/run.sh --attach <name> -- --resume <session-id> -p "<prompt>"`. `--attach` needs no token on the host. Remove the container when you are done: `<engine> rm -f <name>`.

### Copy a run directory out

`<engine> cp <name>:/home/node/work <dest>` copies the clone and its worktrees out of a kept container. The agent controls that copy, so treat it as untrusted data:

1. Read its git state inside the container: `agent-container/run.sh --attach <name> --exec -- git status`.
2. Never run `git` or open an editor in the copy, and never follow a symlink in it.

### Leftover containers

`run.sh` removes its container when it ends, also on Ctrl-C, SIGTERM and SIGHUP. SIGKILL cannot be trapped, so a killed `run.sh` without `--keep` leaves a container that still holds the token.

1. Check that no `run.sh` is still running: `pgrep -af 'run\.sh'` prints nothing.
2. List the leftovers: `<engine> ps -a --filter label=agent-container=run`.
3. Remove each with `<engine> rm -f <name>`.

A smoke test that got SIGKILL leaves containers whose name starts with `agent-container-smoke-`. Remove them the same way.

### Tests

`agent-container/smoke-test.sh` proves the isolation and needs `GH_TOKEN` with read access to the repository. CI runs it on Podman and Docker. Renovate updates the container images monthly.

---

## Adopting the template

1. Create your repository from this template.
2. Run the `setup-repository` skill in Copilot CLI. It sets the default branch, Commands, `ci` steps, security link,
   stack skills and the ruleset (the [manual setup](#manual-setup) below lists the same steps), asks before every
   change, keeps values that are already set and can be run again.
3. Describe your project in this README.

### Manual setup

The steps `setup-repository` applies, for when you do not use it.

1. If your default branch is not `main`, set it in the Repository section of `AGENTS.md` and in both `branches` filters
   of `.github/workflows/ci.yml` (marked `TODO`). Skills and agents refer to `<default-branch>`, so those two files
   are the only places that name it. Until you do, `ci` does not run on your PR.
2. Fill in the Commands section of `AGENTS.md` with your install, build, test and lint commands. The workflow skills and the reviewer run them (not in a spec review).
3. Replace the placeholder step of the `ci` job in `.github/workflows/ci.yml` with your stack's build, test and lint steps. Keep the job name `ci` and the OpenSpec steps (`openspec validate --all --strict`).
4. Change the security advisory link in `.github/ISSUE_TEMPLATE/config.yml` to your repository.
5. Add skills for your stack under `.agents/skills/` if you need them, and reference them from `AGENTS.md`.
6. Once the PR is merged, require the `ci` check in a branch ruleset on your default branch.

Create Stories and bug reports with the `write-story` and `write-bug-report` skills, then work on a Story with `write-spec` and, once its spec is merged, `implement-spec`, and on the rest with `fix-bug` or `do-chore`.

---

## Maintaining the template

- **OpenSpec:** upgrade the OpenSpec CLI, set the profile and workflows as in the `openspec` job of `.github/workflows/update-skills.yml` (both are global settings), then run `openspec update` and `openspec --version > .openspec-version`. It regenerates `.agents/skills/openspec-*`, so never edit those by hand.
- **Vendored skills:** copied unchanged from upstream, so never edit them locally. Update them with `gh skill update --all --dir .agents/skills`, which reads the source from the `metadata` of each `SKILL.md` (see `.agents/skills/VENDORED.md`). `--dir` keeps it from touching skills installed outside the repository. The warnings about skills without GitHub metadata are expected: the template's own workflow skills and the generated `openspec-*` skills are not vendored.
- **Automatic updates:** `.github/workflows/update-skills.yml` runs both updates weekly (Sunday 23:59 UTC) and opens one PR per update (`chore/update-vendored-skills`, `chore/update-openspec`). It is opt-in per repository: its jobs run only when the variable `UPDATE_APP_CLIENT_ID` is set, so they are skipped in repositories that have not set it up. PRs opened with the default token do not trigger `ci`, so the jobs open them with a GitHub App token.
  1. Create a GitHub App with Contents and Pull requests write access and install it on the repository.
  2. Store its private key as the secret `UPDATE_APP_PRIVATE_KEY` first, then its Client ID as the variable `UPDATE_APP_CLIENT_ID`: the variable switches the jobs on, and they fail without the key. Variables and secrets are not copied from the template, so do this in every repository. An organization variable of the same name also switches the jobs on.
  3. The `openspec` job sets the template's OpenSpec profile and workflows. If you change the OpenSpec skill list, change the job too, or its PRs undo your choice.
- **Decision record template:** `docs/decisions/adr-template.md` is copied unchanged from MADR; never edit it locally. The source and upgrade steps are in `docs/decisions/README.md`.

