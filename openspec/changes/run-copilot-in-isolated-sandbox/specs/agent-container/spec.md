# Spec Delta

## Purpose

Lets a developer or the eval runner run Copilot CLI with full permissions in an isolated container that sees no host
file or credential except the tokens passed in at start, so a wrong command cannot reach the rest of the machine.

## ADDED Requirements

### Requirement: The isolation choice is recorded in an ADR

`docs/decisions/0003-run-copilot-in-an-isolated-container.md` SHALL record, with status `accepted`, the comparison of a
full VM, a container, Docker Sandboxes, `agent-vm` and Copilot CLI's own sandboxing, the choice of a hardened container,
its security boundary, its known limits and when to revisit the choice.

#### Scenario: Reader looks for the security boundary

- **WHEN** a reader opens ADR 0003
- **THEN** it states that the container shares the host kernel and mounts no host path, and lists the known limits:
  kernel escapes, open egress (including an engine API that the host exposes on the network without authentication and a
  cloud metadata endpoint that the container can reach), no process, memory or disk limit, engine configuration that the
  user sets, the tokens the agent can read, the tokens shown by `inspect` while the container exists, and a copied run
  directory whose `.git`, symlinks and files the agent controls

#### Scenario: Reader asks why not a VM

- **WHEN** a reader looks for why a VM or Docker Sandboxes was not chosen
- **THEN** the ADR gives the reason for each and names them as the path to revisit when the shared kernel is no longer
  acceptable

### Requirement: One command starts Copilot in the container

`agent-container/run.sh <owner/repo>` SHALL build the image if needed, start a new container, clone the repository
inside it and start `copilot --allow-all` in the clone. Arguments after `--` SHALL be passed to `copilot` after
`--allow-all`, so it can run non-interactively. With `--exec`, they SHALL instead run as a command in the clone, with
the same isolation and the caller's standard input. A failed clone SHALL stop the start with a non-zero exit.

#### Scenario: Interactive start

- **WHEN** a developer runs `agent-container/run.sh kunman93/ai-template-repository` with `GH_TOKEN` exported
- **THEN** an interactive Copilot session starts in a clone of that repository inside the container

#### Scenario: Non-interactive start

- **WHEN** a script runs `agent-container/run.sh <owner/repo> -- -p "<prompt>" --no-ask-user` with `GH_TOKEN` set
- **THEN** Copilot runs the prompt in the clone without waiting for input, and the command exits when Copilot exits

#### Scenario: Shell in the container

- **WHEN** a developer runs `agent-container/run.sh --exec <owner/repo> -- bash` with `GH_TOKEN` set
- **THEN** a shell starts in the clone inside the same isolated container, instead of Copilot

#### Scenario: Input piped to a command

- **WHEN** a script runs `printf 'hi\n' | agent-container/run.sh --exec <owner/repo> -- cat` with `GH_TOKEN` set
- **THEN** it prints `hi`

#### Scenario: Redirected output

- **WHEN** a script runs `agent-container/run.sh --attach eval-run-1 --exec -- git status > status.txt` in a
  terminal
- **THEN** `status.txt` holds the output of `git status` with no terminal line-ending translation and no stderr

### Requirement: The start fails fast on missing input

A start of a new container SHALL stop with an error and start no container when `GH_TOKEN` is empty, when no
repository is given, or when neither Podman nor Docker is installed. `run.sh --attach` needs neither `GH_TOKEN` nor a
repository.

#### Scenario: Token missing

- **WHEN** `run.sh <owner/repo>` runs without `GH_TOKEN` in its environment
- **THEN** it exits non-zero with a message that names `GH_TOKEN`, and no container is started

#### Scenario: No repository given

- **WHEN** `run.sh` runs with `GH_TOKEN` set but without `<owner/repo>` and without `--attach`
- **THEN** it exits non-zero with its usage, and no container is started

#### Scenario: No engine installed

- **WHEN** neither `podman` nor `docker` is on the `PATH` and `CONTAINER_ENGINE` is not set
- **THEN** `run.sh` exits non-zero with a message that names both engines

### Requirement: Copilot has full rights in the clone

Inside the container, Copilot SHALL read, edit and delete files in the clone and run commands without permission
prompts.

#### Scenario: Agent deletes a file and runs a command

- **WHEN** Copilot in the container deletes a file of the clone and runs a shell command
- **THEN** both succeed without a permission prompt

### Requirement: The container sees no host file

The container SHALL mount no host path: it SHALL have no mount but the engine's own (the root filesystem `/` itself,
`/proc`, `/sys` and `/dev` with their submounts, and the engine's `/etc/hosts`, `/etc/resolv.conf`, `/etc/hostname` and
`/run/.containerenv`). Files outside the container, including the host user's home directory, `~/.ssh` and the host's
`gh` login, SHALL NOT be readable from it, and no SSH agent SHALL be forwarded.

#### Scenario: Agent reads the host's SSH keys

- **WHEN** a command in the container looks for the host user's `~/.ssh` or a file in the host user's home directory
- **THEN** it finds nothing of the host

#### Scenario: Agent uses the host's gh login

- **WHEN** a command in the container looks for the host's `gh` configuration or an SSH agent socket
- **THEN** neither exists, and `gh` authenticates only with the passed token

### Requirement: The container gets no host settings

The container SHALL get no variable from the host's environment or the user's engine configuration except `GH_TOKEN` and
`COPILOT_GITHUB_TOKEN`, so no proxy setting, which can hold a proxy password, reaches it. The engines' own fixed
variables, such as `HOSTNAME` and `TERM`, are allowed.

#### Scenario: Host has proxy settings with a password

- **WHEN** the host's environment, and for Docker its client configuration, set proxies whose URL holds a password
- **THEN** no variable in the container holds that password

#### Scenario: Podman configuration sets variables

- **WHEN** the user's Podman `containers.conf` sets `env_host = true` or an `env` entry with a sentinel value
- **THEN** no variable in the container holds that value

### Requirement: The container has no engine socket

The container SHALL have no access to the Docker or Podman socket of the host and SHALL run with no added capabilities,
with all default capabilities dropped and with `no-new-privileges` set.

#### Scenario: Agent starts a container on the host

- **WHEN** a command in the container looks for a Docker or Podman socket or for `DOCKER_HOST`
- **THEN** none exists, so it cannot control the host's container engine

#### Scenario: Agent gains a capability

- **WHEN** a command in the container reads its capability sets in `/proc/self/status`
- **THEN** the bounding, permitted, effective and ambient sets are empty and `NoNewPrivs` is 1

### Requirement: The token is passed in at start only

`run.sh` SHALL read the token from the caller's `GH_TOKEN` and, when set and not empty, a Copilot token from
`COPILOT_GITHUB_TOKEN`, and pass each into the container by name, never as a command-line argument. It SHALL NOT read
the host's `gh` login or print either token. Neither `run.sh`, the container setup nor the pinned Copilot CLI SHALL
write either token to a file in the clone or the home directory. What the agent outputs is a known limit (ADR 0003).

#### Scenario: Token in the output

- **WHEN** `run.sh` runs with `GH_TOKEN` and `COPILOT_GITHUB_TOKEN`
- **THEN** neither token appears in its output

#### Scenario: Token at rest

- **WHEN** the container has cloned the repository
- **THEN** neither token appears in a file of the clone, including `.git/config`, or in `~/.gitconfig`,
  `~/.git-credentials` and `~/.config/gh`

#### Scenario: Token in Copilot's state

- **WHEN** Copilot has run a phase in the container that runs `git status`, a command whose output holds no token
- **THEN** neither token appears in a file under `~/.copilot`, including its logs and session state

#### Scenario: Host is signed in to gh

- **WHEN** the host is signed in to `gh` and `GH_TOKEN` is empty
- **THEN** `run.sh` stops as for a missing token and does not fall back to the host's login

### Requirement: A token passed as an argument is refused

`run.sh` SHALL refuse a repository, `--keep` or `--attach` argument that contains the non-empty value of `GH_TOKEN` or
`COPILOT_GITHUB_TOKEN`, before it prints a message that echoes the argument or calls the engine.

#### Scenario: Token passed as an argument

- **WHEN** the repository, `--keep` or `--attach` argument of `run.sh` contains the non-empty value of `GH_TOKEN`
  or `COPILOT_GITHUB_TOKEN`
- **THEN** `run.sh` exits non-zero without printing the token, and no container is started

### Requirement: Git, gh and Copilot authenticate with the passed tokens

Inside the container, `git` over HTTPS and `gh` SHALL authenticate with `GH_TOKEN`. Copilot CLI SHALL authenticate with
`COPILOT_GITHUB_TOKEN` when it is passed, else with `GH_TOKEN`. When `GH_TOKEN`
can read its GitHub user, commits SHALL get that user's name, or its login when the name is empty, and its noreply
email. Otherwise no identity is set and `user.useConfigOnly` is true, so a commit fails instead of using a made-up
author.

#### Scenario: Agent commits and pushes

- **WHEN** Copilot in the container commits on a new branch and pushes it, with a `GH_TOKEN` that can write to the
  repository
- **THEN** the push succeeds with `GH_TOKEN` and the commit's author is `GH_TOKEN`'s GitHub user

#### Scenario: Copilot with a separate token

- **WHEN** `run.sh` starts with a `GH_TOKEN` that can write to the repository but has no "Copilot Requests" and a
  `COPILOT_GITHUB_TOKEN` that has only "Copilot Requests"
- **THEN** Copilot runs in the container with `COPILOT_GITHUB_TOKEN`, and a commit it makes on a new branch pushes
  with `GH_TOKEN`

#### Scenario: No separate Copilot token

- **WHEN** `run.sh` starts with `COPILOT_GITHUB_TOKEN` unset or empty
- **THEN** the container has no `COPILOT_GITHUB_TOKEN`, so Copilot falls back to `GH_TOKEN`

#### Scenario: Token cannot read its user

- **WHEN** the token is a GitHub Actions token that cannot read `/user`
- **THEN** the container still starts and clones, and `git commit` fails because no identity is set

### Requirement: Changes reach the host through git

Changes made in the container SHALL reach the host only through `git push` to the remote. The one exception is a kept
container, whose run directory the caller copies out (see "A caller can keep the container"). Unless the caller asked
to keep it, the container SHALL be removed when the run ends, also when `run.sh` gets SIGINT, SIGTERM or SIGHUP.

#### Scenario: Developer gets the agent's work

- **WHEN** the agent pushed a branch and the container exited
- **THEN** the developer fetches the branch on the host, and no container of the run remains

### Requirement: A signal ends a phase without a terminal at once

For a container that is not kept, SIGINT, SIGTERM or SIGHUP to `run.sh` during a phase whose standard input or
standard output is not a terminal SHALL remove the container without waiting for the phase to end. A phase that holds
the terminal is the exception: there the signal takes effect when the phase ends.

#### Scenario: Only run.sh gets SIGTERM during a phase

- **WHEN** a phase of `run.sh` without `--keep` runs with standard input that is not a terminal, and only the `run.sh`
  process gets SIGTERM
- **THEN** the container is removed right away, which ends the phase

### Requirement: Leftover containers can be found

Every container SHALL carry the label `agent-container`, with the value `kept` for a kept container and `run`
otherwise, so one that a SIGKILL of `run.sh` leaves behind can be found and removed without touching kept ones.

#### Scenario: run.sh is killed with SIGKILL

- **WHEN** `run.sh` without `--keep` is killed with SIGKILL during a run
- **THEN** its container remains, and `<engine> ps -a --filter label=agent-container=run` lists it, and no kept
  container, so that the developer can remove it with `<engine> rm -f`

#### Scenario: A kept start fails or is interrupted

- **WHEN** `run.sh --keep eval-run-1 <owner/repo>` fails in its prepare script or gets SIGINT before the prepare
  succeeds
- **THEN** no container `eval-run-1` remains, and the same name can be used again

#### Scenario: A kept name is in use

- **WHEN** `run.sh --keep eval-run-1 <owner/repo>` runs while a container `eval-run-1` exists
- **THEN** it exits non-zero with a message that names `eval-run-1`, and the existing container is untouched

#### Scenario: Two kept starts use the same name at once

- **WHEN** two `run.sh --keep eval-run-1 <owner/repo>` starts run at the same time
- **THEN** one keeps running and the other exits non-zero, and the failed start removes nothing of the running one

### Requirement: A caller can keep the container

`run.sh --keep <name>` SHALL name the container and keep it running after the run, so a caller can copy the run
directory, with the clone and every sibling worktree, out of it and then remove the container itself.

#### Scenario: Eval runner saves the run directory

- **WHEN** the eval runner starts a run with `--keep eval-run-1` and the run ends
- **THEN** the container `eval-run-1` still exists, and the runner can copy its run directory out and remove it

#### Scenario: Eval runner aborts a phase

- **WHEN** the eval runner kills `run.sh` during a phase of the kept container `eval-run-1`
- **THEN** the phase may still run inside the container, and `<engine> rm -f eval-run-1` stops it and removes the
  container

### Requirement: A caller can continue a run in a kept container

`run.sh --attach <name> [--exec] [-- <args>]` SHALL run `copilot --allow-all <args>`, or with `--exec` the given
command, in the clone of the running container `<name>`, with the same `~/.copilot`, so a later phase can resume the
session of an earlier one. It SHALL take no repository and no `--keep`, start no container and remove none, and
SHALL exit non-zero when the container is not running or lacks the labels `agent-container=kept` and
`agent-container.repo`.

#### Scenario: Second phase resumes the session

- **WHEN** a caller ran a phase with `run.sh --keep eval-run-1 <owner/repo> -- -p "<prompt>" --session-id <uuid>` and
  then runs `run.sh --attach eval-run-1 -- -p "<prompt>" --resume <uuid> --model <model>`
- **THEN** Copilot finds the session of the first phase, the second phase sees the first phase's changes in the clone,
  and the container still exists afterwards

#### Scenario: Attach to a missing container

- **WHEN** a caller runs `run.sh --attach no-such-run -- -p "<prompt>"`
- **THEN** it exits non-zero with a message that names `no-such-run`, and no container is started

#### Scenario: Attach to a container that run.sh did not keep

- **WHEN** a caller runs `run.sh --attach <name>` for a running container without the label `agent-container=kept`
  or without `agent-container.repo`
- **THEN** it exits non-zero, names the missing label, and runs nothing in the container

#### Scenario: Attach with a repository

- **WHEN** a caller runs `run.sh --attach eval-run-1 <owner/repo>` or `run.sh --attach eval-run-1 --keep other`
- **THEN** it exits non-zero with its usage, and nothing runs in the container

#### Scenario: Attach without a host token

- **WHEN** `GH_TOKEN` is not set and a caller runs `run.sh --attach eval-run-1 --exec -- git status` for a kept
  container
- **THEN** the command runs in the clone with the token passed at the container's start

### Requirement: The container runs on Podman or Docker

`run.sh` SHALL use the engine named in `CONTAINER_ENGINE` when it is set, otherwise Podman when it is installed, and
otherwise Docker, with the same isolation on each.

#### Scenario: Both engines installed

- **WHEN** Podman and Docker are both installed and `CONTAINER_ENGINE` is not set
- **THEN** `run.sh` uses Podman

#### Scenario: Only Docker installed

- **WHEN** only Docker is installed
- **THEN** `run.sh` uses Docker, and the smoke tests pass on it

#### Scenario: CONTAINER_ENGINE override

- **WHEN** Podman and Docker are both installed and `CONTAINER_ENGINE=docker` is set
- **THEN** `run.sh` uses Docker

### Requirement: Smoke tests prove the isolation

`agent-container/smoke-test.sh` SHALL start the container through `run.sh` and fail when a requirement on host files,
the engine socket, capabilities, host settings or either token does not hold, when the clone fails, when `<engine>
inspect` lists a mount, or when `--attach` misses the kept clone. It SHALL put no token on a command line and remove
its container and temporary files also when a check fails.

#### Scenario: A change mounts the home directory

- **WHEN** a change makes `run.sh` mount the host's home directory and `smoke-test.sh` runs on Podman or on Docker
- **THEN** the smoke test fails and names the extra mount

#### Scenario: A change mounts a host file at an allowed path

- **WHEN** a change makes `run.sh` bind-mount a host file at `/etc/hostname` and `smoke-test.sh` runs
- **THEN** the smoke test fails and names the mount, and no container of the test remains

#### Scenario: A change drops --cap-drop=ALL

- **WHEN** a change removes `--cap-drop=ALL` from `run.sh` and `smoke-test.sh` runs
- **THEN** the smoke test fails and names the non-empty capability set

#### Scenario: A change writes the token into the clone

- **WHEN** a change makes the container clone with the token in the remote URL and `smoke-test.sh` runs
- **THEN** the smoke test fails and names the file that holds the token, without printing the token

#### Scenario: Isolation holds

- **WHEN** `smoke-test.sh` runs against an unchanged `run.sh` with a token that can read the repository
- **THEN** it passes and prints each check it made, including the `--attach` check

### Requirement: Smoke tests run on changes to the container

A workflow SHALL run `smoke-test.sh` on Podman and on Docker for every pull request that changes `agent-container/`,
`.openspec-version` or that workflow. It SHALL NOT be part of the required `ci` check, and it SHALL need no real
Copilot token.

#### Scenario: Pull request changes run.sh

- **WHEN** a pull request changes `agent-container/run.sh`
- **THEN** the smoke tests run on Podman and on Docker and report their result on the pull request

#### Scenario: Pull request does not touch the container

- **WHEN** a pull request changes only files outside `agent-container/`, `.openspec-version` and that workflow
- **THEN** the smoke test workflow does not run

### Requirement: The images are pinned and kept current

`agent-container/Containerfile` SHALL pin every image it uses by digest, and Renovate SHALL update those digests.

#### Scenario: New Copilot CLI release

- **WHEN** a new Copilot CLI image is published
- **THEN** Renovate opens a pull request that updates its tag and digest in `agent-container/Containerfile`

### Requirement: The README documents the container

`README.md` SHALL list `agent-container/` among the included files and describe the prerequisites, the fine-grained
tokens for the repository and for Copilot and their permissions, how to start Copilot in the container interactively and
non-interactively, and that a copied run directory is untrusted.

#### Scenario: Developer wants to start Copilot in the container

- **WHEN** a developer reads `README.md`
- **THEN** they find the engine prerequisite, which tokens to create, and the command to start Copilot in the container

#### Scenario: Developer copies a run directory out

- **WHEN** a developer reads how to copy a run directory out of a kept container
- **THEN** the README tells them to read git state with `--attach --exec` in the container, and not to run `git`, open
  an editor or follow a symlink in the copy
