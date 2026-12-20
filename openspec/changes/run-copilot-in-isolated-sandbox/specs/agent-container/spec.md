# Spec Delta

## Purpose

Lets a developer or the eval runner run Copilot CLI with full permissions in an isolated container that sees no host
file or credential except the token passed in at start, so a wrong command cannot reach the rest of the machine.

## ADDED Requirements

### Requirement: The isolation choice is recorded in an ADR

`docs/decisions/0003-run-copilot-in-an-isolated-container.md` SHALL record, with status `accepted`, the comparison of a
full VM, a container, Docker Sandboxes, `agent-vm` and Copilot CLI's own sandboxing, the choice of a hardened container,
its security boundary, its known limits and when to revisit the choice.

#### Scenario: Reader looks for the security boundary

- **WHEN** a reader opens ADR 0003
- **THEN** it states that the container shares the host kernel and mounts no host path, and lists the known limits:
  kernel escapes, open egress, a token the agent can read, and the token shown by `inspect` while the container
  exists

#### Scenario: Reader asks why not a VM

- **WHEN** a reader looks for why a VM or Docker Sandboxes was not chosen
- **THEN** the ADR gives the reason for each and names them as the path to revisit when the shared kernel is no longer
  acceptable

### Requirement: One command starts Copilot in the container

`agent-container/run.sh <owner/repo>` SHALL build the image if needed, start a new container, clone the repository
inside it and start `copilot --allow-all` in the clone. Arguments after `--` SHALL be passed to `copilot` after
`--allow-all`, so it can run non-interactively. With `--exec`, they SHALL instead run as a command in the clone, with
the same isolation. A failed clone SHALL stop the start with a non-zero exit.

#### Scenario: Interactive start

- **WHEN** a developer runs `agent-container/run.sh kunman93/ai-template-repository` with `GH_TOKEN` exported
- **THEN** an interactive Copilot session starts in a clone of that repository inside the container

#### Scenario: Non-interactive start

- **WHEN** a script runs `agent-container/run.sh <owner/repo> -- -p "<prompt>" --no-ask-user` with `GH_TOKEN` set
- **THEN** Copilot runs the prompt in the clone without waiting for input, and the command exits when Copilot exits

#### Scenario: Shell in the container

- **WHEN** a developer runs `agent-container/run.sh --exec <owner/repo> -- bash` with `GH_TOKEN` set
- **THEN** a shell starts in the clone inside the same isolated container, instead of Copilot

### Requirement: The start fails fast on missing input

`run.sh` SHALL stop with an error and start no container when `GH_TOKEN` is empty, when no repository is given, or
when neither Podman nor Docker is installed.

#### Scenario: Token missing

- **WHEN** `run.sh` runs without `GH_TOKEN` in its environment
- **THEN** it exits non-zero with a message that names `GH_TOKEN`, and no container is started

#### Scenario: No repository given

- **WHEN** `run.sh` runs with `GH_TOKEN` set but without `<owner/repo>`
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

`run.sh` SHALL read the token from `GH_TOKEN` in the caller's environment and pass it into the container as an
environment variable by name, never as a command-line argument. It SHALL NOT read the host's `gh` login and SHALL NOT
print the token. Neither `run.sh`, the container setup nor the Copilot CLI version that the image pins SHALL write the
token to a file in the clone or the home directory. What the agent itself outputs is a known limit (see ADR 0003).

#### Scenario: Token in the output

- **WHEN** `run.sh` runs with a token
- **THEN** the token does not appear in its output

#### Scenario: Token at rest

- **WHEN** the container has cloned the repository
- **THEN** the token appears in no file of the clone, including `.git/config`, and in none of `~/.gitconfig`,
  `~/.git-credentials` and `~/.config/gh`

#### Scenario: Token in Copilot's state

- **WHEN** Copilot has run a phase in the container that runs `git status`, a command whose output holds no token
- **THEN** the token appears in no file under `~/.copilot`, including its logs and session state

#### Scenario: Host is signed in to gh

- **WHEN** the host is signed in to `gh` and `GH_TOKEN` is empty
- **THEN** `run.sh` stops as for a missing token and does not fall back to the host's login

### Requirement: Git and gh authenticate with the token

Inside the container, `git` over HTTPS, `gh` and Copilot CLI SHALL authenticate with the passed token. When the token
can read its GitHub user, commits SHALL get that user's name, or its login when the name is empty, and its noreply
email. Otherwise no identity is set and `user.useConfigOnly` is true, so a commit fails instead of using a made-up
author.

#### Scenario: Agent commits and pushes

- **WHEN** Copilot in the container commits on a new branch and pushes it with a token that can write to the repository
- **THEN** the push succeeds and the commit's author is the token's GitHub user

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

### Requirement: A signal ends a non-interactive phase at once

For a container that is not kept, SIGINT, SIGTERM or SIGHUP to `run.sh` during a non-interactive phase SHALL remove
the container without waiting for the phase to end.

#### Scenario: Only run.sh gets SIGTERM during a phase

- **WHEN** a non-interactive phase of `run.sh` without `--keep` runs, and only the `run.sh` process gets SIGTERM
- **THEN** the container is removed right away, which ends the phase

### Requirement: Leftover containers can be found

Every container SHALL carry the label `agent-container`, with the value `kept` for a kept container and `run`
otherwise, so one that a SIGKILL of `run.sh` leaves behind can be found and removed without touching kept ones.

#### Scenario: run.sh is killed with SIGKILL

- **WHEN** `run.sh` without `--keep` is killed with SIGKILL during a run
- **THEN** its container remains, and `<engine> ps -a --filter label=agent-container=run` lists it, and no kept
  container, so that the developer can remove it with `<engine> rm -f`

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
command, in the clone of the running container `<name>`, with the same run directory and the same `~/.copilot`, so a
later phase can resume the session of an earlier one. It SHALL take no repository, start no container and remove none.
When no running container has that name, it SHALL exit non-zero.

#### Scenario: Second phase resumes the session

- **WHEN** a caller ran a phase with `run.sh --keep eval-run-1 <owner/repo> -- -p "<prompt>" --session-id <uuid>` and
  then runs `run.sh --attach eval-run-1 -- -p "<prompt>" --resume <uuid> --model <model>`
- **THEN** Copilot finds the session of the first phase, the second phase sees the first phase's changes in the clone,
  and the container still exists afterwards

#### Scenario: Attach to a missing container

- **WHEN** a caller runs `run.sh --attach no-such-run -- -p "<prompt>"`
- **THEN** it exits non-zero with a message that names `no-such-run`, and no container is started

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
the engine socket and capabilities, or the token does not hold, when the clone fails, or when `run.sh --attach` does
not reach the same clone of its kept container. No check SHALL put the token on a command line.

#### Scenario: A change mounts the home directory

- **WHEN** a change makes `run.sh` mount the host's home directory and `smoke-test.sh` runs on Podman or on Docker
- **THEN** the smoke test fails and names the extra mount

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

A workflow SHALL run `smoke-test.sh` on Podman and on Docker for every pull request that changes `agent-container/` or
that workflow. It SHALL NOT be part of the required `ci` check, and it SHALL need no Copilot token.

#### Scenario: Pull request changes run.sh

- **WHEN** a pull request changes `agent-container/run.sh`
- **THEN** the smoke tests run on Podman and on Docker and report their result on the pull request

#### Scenario: Pull request does not touch the container

- **WHEN** a pull request changes only files outside `agent-container/` and that workflow
- **THEN** the smoke test workflow does not run

### Requirement: The images are pinned and kept current

`agent-container/Containerfile` SHALL pin every image it uses by digest, and Renovate SHALL update those digests.

#### Scenario: New Copilot CLI release

- **WHEN** a new Copilot CLI image is published
- **THEN** Renovate opens a pull request that updates its tag and digest in `agent-container/Containerfile`

### Requirement: The README documents the container

`README.md` SHALL list `agent-container/` among the included files and describe the prerequisites, the fine-grained
token and its permissions, and how to start Copilot in the container interactively and non-interactively.

#### Scenario: Developer wants to start Copilot in the container

- **WHEN** a developer reads `README.md`
- **THEN** they find the engine prerequisite, which token to create, and the command to start Copilot in the container
