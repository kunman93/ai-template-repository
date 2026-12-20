# Design

## Context

- See proposal.md for the motivation. The requirements are in `specs/agent-container/spec.md`.
- Host of the maintainer: EndeavourOS (Arch-based), KVM available, Docker Engine 29 (rootful, `runc`). Podman,
  gVisor and Docker Sandboxes are not installed.
- Copilot CLI authenticates with `COPILOT_GITHUB_TOKEN`, `GH_TOKEN` or `GITHUB_TOKEN`, in that order. A fine-grained
  token needs the "Copilot Requests" permission. `gh` reads `GH_TOKEN`.
- `--allow-all` allows all tools, paths and URLs. In a `-p` run, a request that would prompt is denied, so unattended
  work needs it.
- GitHub publishes `ghcr.io/github/copilot-cli` per release, with a checksum-verified `copilot` binary on Debian trixie
  and auto-update turned off. It is a server-mode image (entrypoint `copilot-server`, port 4321) and has no `git`, `gh`
  or Node, so it is not used as a base, only as the source of the binary.
- The OpenSpec CLI 2.4.1 needs Node 22.20 or later. Debian trixie ships Node 20, so the image cannot take Node from
  apt.
- ADR 0002 requires every eval run to execute in "the isolated container of #32". The run's clone and the worktrees
  that `use-worktree` creates as its siblings lie in one run directory inside the container. The orchestrator saves it
  as `workdir/` before it removes the container. `AGENTS.md` already lets the agent running the evals start and remove
  the run's container.
- ADR 0002 leaves open whether `copilot -p --resume <session> --model <model>` continues a session on another model.
  A test on the host with Copilot CLI 1.0.129 showed that it does: a codeword given on `claude-sonnet-5.5` was
  recalled after `--resume` on `claude-opus-5.5`, and the session's events show one `session.resume` and one
  `session.model_change`. `--session-id <uuid>` sets the ID of a new session, so a caller can choose it before the
  first phase instead of parsing it from the output.

## Goals / Non-Goals

**Goals:**

- One script that starts Copilot with full permissions in a container that sees no host file or credential but the
  passed token, for a developer and for the eval runner.
- Smoke tests that prove the isolation on every change to it.

**Non-Goals:**

- Network egress filtering. The run needs GitHub and the Copilot API, and ADR 0002 already chose detection over a
  per-host filter.
- The eval runner (#120). This change gives it `run.sh --keep` and `--attach`; the runner owns the phases, the
  copy-out and the removal.
- A devcontainer or editor integration. The developer reads the agent's work after `git fetch`.
- Persistent Copilot state across runs. Each new container starts with an empty `~/.copilot`; only the phases of one
  kept container share it.
- Testing Windows hosts, and macOS hosts in CI. On macOS, Podman and Docker Desktop run containers in a Linux VM, so
  the boundary there is at least as strong.

## Decisions

### A hardened container, not a VM

- Chosen: a container with no host mount, all capabilities dropped and `no-new-privileges`, on rootless Podman when it
  is installed and on Docker otherwise.
- The threat is an agent that makes mistakes: a wrong `rm`, a `git push` to the wrong remote, a read of `~/.ssh`. A
  container stops every path the Story names. A deliberate kernel exploit is out of scope and recorded as a limit.
- Rootless Podman is preferred: an escape lands as the host user, not as root, and there is no daemon socket. Docker is
  supported because most template users have it.
- Alternatives:
  - **Full VM (Lima, QEMU):** the strongest boundary, but it needs a guest image, provisioning and a share setup, and it
    boots for every eval run. It is the revisit path.
  - **Docker Sandboxes (`sbx`):** a microVM with Copilot support, but on Linux it supports only Ubuntu 24.04 or later,
    needs a Docker account and sends telemetry, and SSH-agent forwarding is on by default. It is also a revisit path.
  - **`agent-vm` (`sylvinus/agent-vm`):** a Lima VM per project, but it has no Copilot integration, and `.git` is
    read-only by default.
  - **Copilot CLI `--sandbox`:** only shell commands are OS-sandboxed (bubblewrap); file edits follow the policy
    best-effort, and `git` and `gh` use the host's login through a proxy. It fails the credential criterion.
  - **gVisor or the Podman `krun` runtime:** a stronger kernel boundary with container UX, but another dependency that
    is not installed and less proven. A later change can add it as an option.

### Clone inside the container, mount nothing

- The container clones the repository with the token. It mounts no host path, so nothing on the host is writable from
  it.
- A mounted checkout would let the agent write `.git/config` (`core.fsmonitor`, `core.pager`) or `.git/hooks`. The next
  `git status` on the host, including the one an editor runs, would execute that code as the host user.
- Changes leave through `git push`. The one exception is a kept container: the eval runner copies its run directory
  out, with unpushed files and worktrees, because grading needs them.
- The run directory is `/home/node/work`, and the clone is `/home/node/work/<repo>`. Worktrees that `use-worktree`
  creates as siblings of the clone stay inside the run directory.

### The image

- `FROM node:<lts>-trixie-slim@sha256:...`: Node for the OpenSpec CLI, Debian for `git` and `gh` from apt.
- `COPY --from=ghcr.io/github/copilot-cli:<version>@sha256:... /usr/local/bin/copilot /usr/local/bin/copilot`: the
  checksum-verified binary of the official image, so Copilot is not installed from npm. Only stable release tags are
  used, no prerelease.
- The OpenSpec CLI is installed at the version in `.openspec-version`, passed in as a build argument by `run.sh`.
- It runs as the image's non-root user `node`. The npm global prefix is in its home directory, so the OpenSpec sync of
  `AGENTS.md` (`npm install --global`) works without root. Installing system packages needs a change to the image.
- `COPILOT_AUTO_UPDATE=false`: the version comes from the pinned image, and Renovate updates it.
- `tini` from apt is the `ENTRYPOINT`, so PID 1 reaps the zombies of `exec` phases. The engines' `--init` would
  bind-mount a host binary into the container instead.

### Start: `run.sh` and the prepare script

- `run.sh [--keep <name>] [--exec] <owner/repo> [-- <args>]` and `run.sh --attach <name> [--exec] [-- <args>]` on the
  host.
- A start:
  1. Fails fast when the repository is missing, `GH_TOKEN` is empty, or no engine is found.
  2. Picks the engine: `CONTAINER_ENGINE`, else `podman`, else `docker`.
  3. Builds the image from `agent-container/` with the OpenSpec version as build argument. The build is cached.
  4. Starts the container detached, with `sleep infinity` as its command under the image's `tini`, `--cap-drop=ALL`,
     `--security-opt=no-new-privileges`, `-e GH_TOKEN` (by name, so the value is not in the process list or shell
     history), the labels `agent-container=kept` with `--keep` or `agent-container=run` without, and
     `agent-container.repo=<owner/repo>`, the name from `--keep` or a generated one, and no `--init`, `-v`, `--mount`,
     `-p`, `--privileged` or socket.
  5. Without `--keep`, sets a trap on `EXIT`, `INT`, `TERM` and `HUP` that removes the container.
  6. Runs the prepare script with `<engine> exec`, then the phase (below). A failed prepare exits non-zero. Every exec
     without `-it` runs in the background with `<&0`, so stdin still reaches it, and `run.sh` waits for it with `wait`
     and takes its exit code. Bash runs a trap only after a foreground command ends, but a trapped signal interrupts
     `wait` at once. So a SIGTERM sent to only `run.sh`, for example by the eval runner's timeout, removes the
     container right away. The `-it` exec stays in the foreground, because it needs the terminal, and Ctrl-C there
     reaches the engine client too. Known limit: a signal sent to only `run.sh` during an interactive phase removes
     the container only when the phase ends.
- `--attach <name>` checks that a running container `<name>` exists, else fails fast, reads the repository from its
  label with `<engine> inspect`, and runs only the phase. It needs no `GH_TOKEN` on the host: the container still holds
  the one passed at start. It uses the same engine choice, so the caller keeps `CONTAINER_ENGINE` the same across
  phases.
- The phase is `<engine> exec -w /home/node/work/<repo>` with `-it` only when stdin is a terminal, running
  `copilot --allow-all <args>`, or with `--exec` the given command. `run.sh` exits with its exit code. The caller's
  arguments come after `--allow-all`, so a caller such as ADR 0002's `--allow-all-tools` only repeats a subset of it.
- Every phase of a kept container runs as `node` in the same filesystem, so `~/.copilot` and its sessions carry over
  and `copilot --resume <session> --model <model>` continues an earlier phase. The caller copies out with
  `<engine> cp <name>:/home/node/work <dest>` and removes with `<engine> rm -f <name>`.
- The engines do not forward a signal to a non-terminal `exec` process. A phase whose `run.sh` is killed can keep
  running in the container, so a caller that aborts a phase removes the container with `<engine> rm -f <name>`.
- No process can trap SIGKILL, so a `run.sh` without `--keep` that is killed with it leaves its container, with the
  token. Its label makes it findable: the README documents `<engine> ps -a --filter label=agent-container=run` and
  `<engine> rm -f`. `-a` also lists containers that a reboot stopped, which still hold the token in their config. The
  value `run` leaves out kept containers, so the cleanup cannot remove an eval run in progress. A lifetime cap on
  `sleep` was rejected: an eval run can be long, and a cap would kill a valid run.
- The prepare script in the image:
  1. `gh auth setup-git`, so `git` over HTTPS asks `gh`, which reads `GH_TOKEN`. No token is written to a file.
  2. Sets `user.useConfigOnly=true`. When `gh api user` works, sets `user.name` to the user's name, or its login when
     the name is empty, and `user.email` to `<id>+<login>@users.noreply.github.com`. A GitHub Actions token cannot read
     its user, so the identity stays unset and a commit fails loudly.
  3. Clones `https://github.com/<owner/repo>.git` into the run directory, with no token in the URL.
- `GH_TOKEN` is the only variable passed in. Copilot falls back to it, so a second variable for the same value is not
  needed.

### Smoke tests through `run.sh --exec`

- `smoke-test.sh` runs its checks as an `--exec` command, so it tests the exact flags `run.sh` uses, not a copy of them.
- Mounts: every mount point in `/proc/self/mountinfo` outside the allowlist fails and is named. The allowlist is `/`
  itself, `/proc`, `/sys` and `/dev` with their submounts, `/etc/hosts`, `/etc/resolv.conf`, `/etc/hostname` and
  `/run/.containerenv`. The implementation confirms on both engines that an unchanged `run.sh` needs no other entry.
  This catches a mounted home directory even when `node` cannot read it.
- A planted host file: the script creates a file with a random name in the host's home directory. It passes only the
  name into the container, and the check looks for that name in the whole filesystem except `/proc` and `/sys`. Paths
  that `node` cannot read, such as `/root`, are skipped; the mount check covers a mounted host directory there. It
  deletes the file on exit.
- Inside the container it also checks:
  - No `.ssh` directory and no `id_*` key, no `gh` `hosts.yml`, and no `SSH_AUTH_SOCK`.
  - No Unix socket anywhere outside `/proc` and `/sys`, and no `DOCKER_HOST` or `CONTAINER_HOST`.
  - `CapBnd`, `CapPrm`, `CapEff` and `CapAmb` are zero and `NoNewPrivs` is 1 in `/proc/self/status`. `CapEff` alone is
    zero for any non-root user; the bounding set shows a missing `--cap-drop=ALL`.
  - The clone exists and has a commit.
  - The token is in no file of the clone (including `.git`), `~/.gitconfig`, `~/.git-credentials`, `~/.config/gh` or
    `~/.copilot`. CI holds no Copilot token, so there `~/.copilot` stays empty; task 1.5 checks it after real phases.
- The token search everywhere is `grep -rlFf <(printf '%s\n' "$GH_TOKEN")`, so the token is never on a command line
  and a hit prints only the file name.
- On the host it runs with `--keep`, then runs a second command with `--attach` and checks that it sees a marker file
  the first one wrote in the clone. It searches the captured output for the token as above. `<engine> logs` holds only
  the output of PID 1 (`sleep`), so it is not searched. Then it removes the container.
- Each check prints its name and result. The script exits non-zero on the first failure.
- A push needs a token that can write, which CI does not hold. The push and the commit identity are verified by hand
  in the implementation, against the eval sandbox.

### CI workflow

- `.github/workflows/agent-container.yml` runs on `pull_request` with `paths: [agent-container/**,
  .github/workflows/agent-container.yml]`. It runs no branch filter, so it names no default branch.
- A matrix over `podman` and `docker` on `ubuntu-latest`, which has both. `permissions: contents: read`,
  `persist-credentials: false`, and `GH_TOKEN: ${{ github.token }}` so the clone of the repository itself works.
- It is a separate workflow, not a step of `ci`: the required check stays fast and stack-agnostic, and a path filter on
  a required check would leave it pending.

### Renovate

- Add `dockerfile` to `enabledManagers`. Renovate's Dockerfile manager also matches `Containerfile` and the
  `COPY --from` image, so both digests are updated in the monthly run, grouped into one pull request.

## Risks / Trade-offs

- [Shared kernel: a kernel or runtime exploit escapes the container] → The ADR records it. Rootless Podman limits an
  escape to the host user. A VM or `sbx` is the revisit path.
- [Rootful Docker: an escape lands as root] → `run.sh` prefers Podman, and the README says so.
- [Open egress: the agent can send the token or the clone anywhere] → A fine-grained token limited to the needed
  repositories and a short expiry. ADR 0002 detects a run that wanders off.
- [The agent can read the token and print it or commit it] → No mechanism inside the container can prevent this. The
  token's scope and expiry limit the damage, and GitHub push protection blocks known token formats in a push.
- [`<engine> inspect` shows the token while a container exists] → Only the host user can run it, and that user passed
  the token. `run.sh` removes its container on exit, and a caller removes a kept one right after copying out.
- [A kept container, or one whose `run.sh` got SIGKILL, keeps running with the token] → It holds only `sleep`, and
  `<engine> ps -a --filter label=agent-container` lists it for removal.
- [A Copilot CLI update starts writing the token into `~/.copilot`] → A host test of Copilot CLI 1.0.129 with
  `GH_TOKEN`, a fresh `COPILOT_HOME` and a shell command whose output holds no token found the token in none of its
  files. The token the agent itself prints ends up in the session state; that is the risk above, not this one. Task
  1.5 repeats it in the container and fails the change if the token is found. The CI smoke test cannot run Copilot, so
  a Renovate bump of the Copilot image is checked by the eval runner (#120), which can search `~/.copilot` before
  every copy-out.
- [Copilot asks to trust the folder on first start, which an empty `~/.copilot` makes every start] → The
  implementation checks it and, if needed, preseeds the trusted folder in the image.
- [The CI smoke test does not test Copilot or a push] → The hand verification covers both once, including a resumed
  session across two phases, and the eval runner (#120) exercises them on every run.
- [Rootless Podman on the CI runner may need setup] → The first workflow run shows it; the fix stays in the workflow.

## Migration Plan

- Additive: no existing workflow or file depends on the container. Rollback is reverting the change.
