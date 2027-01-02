# Tasks

## 0. Prerequisites

- [x] 0.1 Check whether Podman is installed. If it is not, ask the user for permission before installing it, since it
  changes the host outside the repository. Without permission, do the Podman parts of the tasks below in CI only and
  tell the user

## 1. Image and start script

- [x] 1.1 Write `agent-container/Containerfile` as design.md describes: the pinned `node` LTS trixie-slim base, `git`
  and `gh` from apt, the `copilot` binary copied from the pinned stable `ghcr.io/github/copilot-cli` image, the
  OpenSpec CLI at the build argument's version, the user `node` with a user-owned npm prefix,
  `COPILOT_AUTO_UPDATE=false`, `tini` as the entrypoint, and the prepare script. Verify that `podman build` and
  `docker build` succeed and that `copilot --version`, `gh --version`, `git --version` and `openspec --version` run in
  the image as `node`
- [x] 1.2 Write the prepare script: `gh auth setup-git`, `user.useConfigOnly=true`, the git identity from `gh api
  user` (name, else login) only when it succeeds, and the clone into `/home/node/work/<repo>` with no token in the
  URL. Verify that a clone with a token that cannot read `/user` still succeeds and that `git commit` then fails for
  lack of an identity (scenario "Token cannot read its user")
- [x] 1.3 Write `agent-container/run.sh` with `--keep <name>`, `--attach <name>`, `--exec`, `<owner/repo>` and `--
  <args>`, the engine choice, the removal trap set before the detached start that removes only the container with the
  start's own `agent-container.attempt` label (disarmed for `--keep` once the prepare script succeeds), the detached start with the repository label and the `exec` phases of design.md, with `-t` only
  when stdin and stdout are terminals. Verify against the scenarios "Attach with a repository", "Redirected output",
  "A kept start fails or is interrupted", "A kept name is in use", "Two kept starts use the same name at once",
  "Interactive start", "Non-interactive start", "Shell in the
  container",
  "Input piped to a command", "Token missing", "No repository given", "No engine installed", "Host is signed in to
  gh", "Both engines installed", "Only Docker installed", "CONTAINER_ENGINE override", "Eval runner saves the run
  directory", "Attach to a missing container", "Attach to a container that run.sh did not keep" (also a container
  started by hand with the right name), "Attach without a host token", "Eval runner aborts a phase", "Developer gets
  the agent's work" (also after SIGINT, SIGTERM and SIGHUP), "Only run.sh gets SIGTERM during a phase" (start a long
  `--exec` phase with stdin that is not a terminal, for example `run.sh --exec <owner/repo> -- sleep 300 </dev/null
  &`, and send SIGTERM to only the `run.sh` PID) and "run.sh is killed with SIGKILL", that a start through a remote
  Podman connection on Linux (`podman system service` and `CONTAINER_HOST`) succeeds and passes the scenario "Podman
  configuration sets variables", that a failing Podman probe stops the start, and that `shellcheck
  agent-container/*.sh` reports nothing
- [x] 1.4 Start Copilot interactively and with `-p` in the container, and check whether it asks to trust the folder.
  If it does, preseed the trusted folder in the image, and verify that both starts run without a prompt. Verify
  against the scenario "Agent deletes a file and runs a command"
- [x] 1.5 With a token that has "Copilot Requests", run a `-p` phase with `--keep` that creates a sibling worktree
  with `use-worktree` and sets `--session-id <uuid>`, then a second phase with `--attach`, `--resume <uuid>` and
  `--model` set to another model. Verify the scenario "Second phase resumes the session": the second phase knows the
  first phase's context and sees its changes in the clone and the worktree. Verify the scenario "Token in Copilot's
  state", with a first phase whose shell commands print no token, by searching `~/.copilot` for the token as
  design.md's smoke test does. If the token is found, the task fails: stop and tell the user. Remove the container. If
  the CLI cannot resume on another model, tell the user, because ADR 0002 then needs a revision in #120
- [x] 1.6 In `run.sh`, pass `COPILOT_GITHUB_TOKEN` into the container by name when it is set and not empty, and refuse
  a repository, `--keep` or `--attach` argument that contains it, as for `GH_TOKEN`. Name both tokens in the usage
  text. Verify the scenarios "Token passed as an argument" for both tokens and "No separate Copilot token"

## 2. Smoke tests

- [x] 2.1 Write `agent-container/smoke-test.sh` with the checks of design.md, run through `run.sh --exec`, `--keep`
  and `--attach`, with no token on any command line, and the OpenSpec version of the host's `.openspec-version` passed
  to its version check. Confirm on both engines that the mount allowlist of design.md
  covers an unchanged `run.sh`. Verify that it passes on Podman and on Docker against the scenarios "Isolation holds",
  "Agent reads the host's SSH keys", "Agent uses the host's gh login", "Agent starts a container on the host", "Agent
  gains a capability", "Host has proxy settings with a password", "Podman configuration sets variables", "Token in
  the output" and "Token at rest"
- [x] 2.2 Break the isolation on purpose, one at a time and on both engines, and verify that the smoke test fails and
  names the check without printing the token: mount the home directory (scenario "A change mounts the home
  directory"); bind-mount a host file at `/etc/hostname` (scenario "A change mounts a host file at an allowed path");
  mount the Docker socket; drop `--cap-drop=ALL` (scenario "A change drops --cap-drop=ALL"); print the token; clone
  with `x-access-token:<token>@` in the URL (scenario "A change writes the token into the clone"); make `--attach`
  start a new container; on Podman drop `--http-proxy=false` (scenario "Host has proxy settings with a password"),
  then only `--env-host=false`, then only `--unsetenv-all` (both scenario "Podman configuration sets variables"); on
  Docker drop the proxy overrides (scenario "Host has proxy settings with a password"). After each failing run, check
  that no container and no temporary `DOCKER_CONFIG` or `containers.conf` of the test remains. Revert
  each break
- [x] 2.3 Run `smoke-test.sh` 10 times on each engine and verify that every run passes
- [x] 2.4 Ask the user for a repository and a token that can write to it, then verify in the container that a commit
  on a new branch gets the token user's name and noreply email and that the push succeeds (scenarios "Agent commits
  and pushes" and "Developer gets the agent's work"). Fetch the branch on the host, check that no container of the run
  remains, and delete the branch
- [ ] 2.5 Extend `smoke-test.sh` as design.md describes: a random fake `COPILOT_GITHUB_TOKEN` that must reach the
  container and be in no file and not in the output, and a misuse case for it. Break it on purpose on both engines
  and verify that the smoke test fails without printing either token: drop the `-e COPILOT_GITHUB_TOKEN`; pass it
  even when empty; drop its argument refusal; print it; write it into `~/.gitconfig`. Revert each break, then run
  `smoke-test.sh` 10 times on each engine and verify that every run passes (scenarios "Token in the output" and
  "Token at rest")
- [ ] 2.6 Ask the user for a `GH_TOKEN` that can write to the eval sandbox without "Copilot Requests" and a
  `COPILOT_GITHUB_TOKEN` with only "Copilot Requests". Run a `-p` phase with `--keep` in which Copilot commits on a new
  branch and pushes it, and whose commands print no token. Verify the scenario "Copilot with a separate token", and
  "Token in Copilot's state" for both tokens by searching `~/.copilot` as design.md's smoke test does. Delete the branch
  and remove the container

## 3. CI and Renovate

- [x] 3.1 Add `.github/workflows/agent-container.yml` as design.md describes. Verify on the pull request that the
  workflow runs and passes on both engines (scenario "Pull request changes run.sh"). Verify the path filter (scenario
  "Pull request does not touch the container") with a draft pull request that targets the feature branch and changes
  only `README.md`: the workflow must not run. Push a second commit to it that changes only `.openspec-version`: the
  workflow must run. Close it and delete its branch
- [x] 3.2 Add `dockerfile` to `enabledManagers` in `.github/renovate.json`, with a package rule that groups the
  container images into one pull request. Verify with `npx --yes --package renovate -- renovate-config-validator
  .github/renovate.json` that the config is valid and that `LOG_LEVEL=debug npx --yes renovate --platform=local
  --dry-run=lookup` finds both images in `agent-container/Containerfile` (scenario "New Copilot CLI release")

## 4. ADR and README

- [x] 4.1 Copy `docs/decisions/adr-template.md` to `docs/decisions/0003-run-copilot-in-an-isolated-container.md`. Fill
  it in with status `accepted`, the options and decision of design.md, the security boundary, the known limits
  (including the host prerequisite that no unauthenticated engine API and no cloud metadata endpoint is reachable from
  the container, the missing resource limits, the user's engine configuration, and the copied run directory whose
  `.git`, symlinks and files the agent controls), the revisit path and links to ADR 0002 and Story
  #32, and delete the optional sections that are not needed. Verify against the scenarios "Reader looks for the
  security boundary" and "Reader asks why not a VM"
- [x] 4.2 In `README.md`, list `agent-container/` and its workflow under "What is included". Add a section on the
  container: Podman (preferred) or Docker, the fine-grained token with "Copilot Requests" and the repository
  permissions the work needs, exporting it without leaving it in the shell history, and the interactive, `-p`,
  `--exec`, `--keep` and `--attach` starts, and how to find and remove a leftover container with `<engine> ps -a
  --filter label=agent-container=run`, after checking that no `run.sh` is still running, and the containers whose
  name starts with `agent-container-smoke-` from a smoke test that got SIGKILL. Say that a host that needs a
  proxy is not supported, that no unauthenticated engine API and no cloud metadata endpoint may be reachable from the
  container's network, and that a copied run directory is untrusted: read its git state with `--attach --exec` in the
  container, and never run `git`, open an editor or follow a symlink in the copy. Say that Renovate also updates the
  container images. Verify against the scenarios "Developer wants to start Copilot in the container" and "Developer
  copies a run directory out", and that every documented command runs as written
- [x] 4.3 Run `openspec validate --all --strict` and verify that it passes
- [ ] 4.4 Update ADR 0003 and `README.md` for the two tokens: the container holds up to two, the README tells how to
  create each and how to export `COPILOT_GITHUB_TOKEN` like `GH_TOKEN`, and drops the advice that `GH_TOKEN` must be
  the token that fits the run. Verify against the scenarios "Reader looks for the security boundary" and "Developer
  wants to start Copilot in the container", and that every documented command runs as written
- [ ] 4.5 Run `openspec validate --all --strict` and verify that it passes
