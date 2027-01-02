# Design

## Context

- See proposal.md for the motivation. The requirements are in `specs/agent-container/spec.md`.
- Host of the maintainer: EndeavourOS (Arch-based), KVM available, Docker Engine 29 (rootful, `runc`). Podman,
  gVisor and Docker Sandboxes are not installed.
- Copilot CLI authenticates with `COPILOT_GITHUB_TOKEN`, `GH_TOKEN` or `GITHUB_TOKEN`, in that order. A fine-grained
  token needs the "Copilot Requests" permission. `gh` reads `GH_TOKEN`.
- GitHub offers "Copilot Requests" on a fine-grained token only when its repository access is "Public repositories",
  which is read-only. So one fine-grained token cannot both run Copilot and push to a selected repository. `run.sh`
  therefore takes an optional second token in `COPILOT_GITHUB_TOKEN`, which Copilot reads first, while `git` and `gh`
  read only `GH_TOKEN`.
- `--allow-all` allows all tools, paths and URLs. In a `-p` run, a request that would prompt is denied, so unattended
  work needs it.
- GitHub publishes `ghcr.io/github/copilot-cli` per release, with a checksum-verified `copilot` binary on Debian trixie
  and auto-update turned off. It is a server-mode image (entrypoint `copilot-server`, port 4321) and has no `git`, `gh`
  or Node, so it is not used as a base, only as the source of the binary.
- The OpenSpec CLI 2.4.2 needs Node 22.20 or later. Debian trixie ships Node 20, so the image cannot take Node from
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
  passed tokens, for a developer and for the eval runner.
- Smoke tests that prove the isolation on every change to it.

**Non-Goals:**

- Network egress filtering. The run needs GitHub and the Copilot API, and ADR 0002 already chose detection over a
  per-host filter.
- The eval runner (#120). This change gives it `run.sh --keep` and `--attach`; the runner owns the phases, the
  copy-out and the removal. ADR 0002 says an eval container holds only the run's token, but Copilot needs one too:
  #120 decides which Copilot token an eval run passes in `COPILOT_GITHUB_TOKEN`.
- A devcontainer or editor integration. The developer reads the agent's work after `git fetch`.
- Persistent Copilot state across runs. Each new container starts with an empty `~/.copilot`; only the phases of one
  kept container share it.
- Testing Windows hosts, and macOS hosts in CI. On macOS, Podman and Docker Desktop run containers in a Linux VM, so
  the boundary there is at least as strong. The remote Podman client (macOS, and Windows outside WSL2) is tested on
  Linux through `podman system service` and `CONTAINER_HOST`; a real macOS or Windows host is not.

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
  1. Fails fast when the repository, `--keep` or `--attach` argument contains the non-empty value of `GH_TOKEN` or
     `COPILOT_GITHUB_TOKEN` (before any message echoes it or an engine sees it), when the repository is missing,
     `GH_TOKEN` is empty, no engine is found, or with `--keep` a container of that name exists, so the trap of step 5
     only ever removes the container this start created.
  2. Picks the engine: `CONTAINER_ENGINE`, else `podman`, else `docker`.
  3. Builds the image from `agent-container/` with the OpenSpec version as build argument. The build is cached. It
     writes the image ID with `--iidfile`, and the later steps use that ID instead of the tag, because a concurrent
     start can move the shared tag.
  4. Starts the container detached, with `sleep infinity` as its command under the image's `tini`, `--cap-drop=ALL`,
     `--security-opt=no-new-privileges`, `-e GH_TOKEN` and, when it is set and not empty, `-e COPILOT_GITHUB_TOKEN` (by
     name, so the value is not in the process list or shell history), the labels `agent-container=kept` with `--keep` or
     `agent-container=run` without, and `agent-container.repo=<owner/repo>`, the name from `--keep` or a generated one,
     and no `--init`, `-v`, `--mount`, `-p`, `--privileged` or socket. Podman gets `--http-proxy=false`,
     `--env-host=false` and `--unsetenv-all`. `--http-proxy=false` stops it from forwarding the host's proxy variables.
     On a local Podman, `--env-host=false` overrides an `env_host = true` in `containers.conf`, which would otherwise
     pass the whole host environment, and which `--unsetenv-all` does not remove. The remote client (macOS, Windows
     outside WSL2) has no `--env-host` option and does not apply `env_host` at all, which a start through a remote
     connection on Linux confirmed, so `run.sh` leaves the option out there. It probes with `podman info --format
     '{{.Host.ServiceIsRemote}}'`: it leaves the option out only when the probe prints exactly `true`, and a failing
     probe stops the start. `--unsetenv-all` drops every default variable, including the ones an `env` entry of
     `containers.conf` adds. `run.sh` then passes `PATH`, `HOME` and the other variables the image needs with `-e`, with
     the values of the image. Docker gets `HTTP_PROXY`, `HTTPS_PROXY`, `FTP_PROXY`, `NO_PROXY`, `ALL_PROXY` and their
     lower-case forms set empty with `-e`, which overrides the proxies it injects from `~/.docker/config.json`. The
     build of step 3 gets no host proxy either, because its install scripts run third-party code: Podman builds with
     `--http-proxy=false`, and Docker builds with the same variables set empty with `--build-arg`, which overrides the
     proxies of `~/.docker/config.json`.
  5. The trap on `EXIT`, `INT`, `TERM` and `HUP` is set before step 4 starts the container. Step 4 also gives the
     container the label `agent-container.attempt=<random>`, new for every start. The trap removes only the container
     whose ID it finds with that label, never one found by name, so a start that loses a name race to a concurrent
     `--keep` start with the same name removes nothing of the winner. With `--keep` the trap is disarmed once the
     prepare script of step 6 succeeds. So a start that is interrupted, or whose prepare fails, leaves no container
     holding the token, and the name can be used again.
  6. Runs the prepare script with `<engine> exec`, then the phase (below). A failed prepare exits non-zero. The
     prepare exec gets no `-i` and `</dev/null`, because an engine client with `-i` reads stdin as soon as it attaches
     and would swallow input meant for the phase. The phase exec gets `-i`, so the caller's stdin reaches it. A phase
     without `-t` runs in the background with `<&0`, because Bash otherwise gives a background command `/dev/null` as
     stdin, and `run.sh` waits for it with `wait` and takes its exit code. Bash runs a trap only after a foreground
     command ends, but a trapped signal interrupts `wait` at once. So a SIGTERM sent to only `run.sh`, for example by
     the eval runner's timeout, removes the container right away. The `-t` exec stays in the foreground, because it
     needs the terminal, and Ctrl-C there reaches the engine client too. Known limit: a signal sent to only `run.sh`
     during a terminal phase removes the container only when the phase ends.
- `--attach` with a repository, or with `--keep`, exits non-zero with the usage.
- `--attach <name>` checks that a running container `<name>` exists and carries the labels `agent-container=kept` and
  `agent-container.repo`, else fails fast without running anything in it, so it never runs `copilot --allow-all` in a
  container that `run.sh` did not start with its isolation. It reads the repository from its label with `<engine>
  inspect`, and runs only the phase. It needs no `GH_TOKEN` on the host: the container still holds the one passed at
  start. It uses the same engine choice, so the caller keeps `CONTAINER_ENGINE` the same across phases.
- The phase is `<engine> exec -i -w /home/node/work/<repo>`, with `-t` only when stdin and stdout are both terminals, so a redirected output stays free of terminal translation, running `copilot
  --allow-all <args>`, or with `--exec` the given command. `run.sh` exits with its exit code. The caller's arguments
  come after `--allow-all`, so a caller such as ADR 0002's `--allow-all-tools` only repeats a subset of it.
- Every phase of a kept container runs as `node` in the same filesystem, so `~/.copilot` and its sessions carry over
  and `copilot --resume <session> --model <model>` continues an earlier phase. The caller copies out with
  `<engine> cp <name>:/home/node/work <dest>` and removes with `<engine> rm -f <name>`.
- The copied run directory is untrusted. The agent controls the `.git/config` and hooks of its clone and worktrees, and
  can plant symlinks and editor files, so a `git` command or an editor on the host, or a reader that follows a symlink,
  could run its code or read host files. The caller reads the git state it needs (status, diff, log, worktree list)
  with `run.sh --attach <name> --exec` in the container, and uses the copy only as data. The README says so. Making the
  copy-out safe is the eval runner's job (#120), not part of this change.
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
- `GH_TOKEN` and, when set and not empty, `COPILOT_GITHUB_TOKEN` are the only variables taken from the host. Copilot
  reads `COPILOT_GITHUB_TOKEN` first and falls back to `GH_TOKEN`. The proxy settings of step 4 are cleared, so a host
  that needs a proxy to reach GitHub is not supported: the clone fails loudly.

### Smoke tests through `run.sh --exec`

- `smoke-test.sh` runs its checks as an `--exec` command, so it tests the exact flags `run.sh` uses, not a copy of them.
- Mounts: every mount point in `/proc/self/mountinfo` outside the allowlist fails and is named. The allowlist is `/`
  itself, `/proc`, `/sys` and `/dev` with their submounts, `/etc/hosts`, `/etc/resolv.conf`, `/etc/hostname` and
  `/run/.containerenv`. The implementation confirms on both engines that an unchanged `run.sh` needs no other entry.
  This catches a mounted home directory even when `node` cannot read it. On the host, the test also fails when
  `<engine> inspect` lists any mount for the container. That catches a bind at an allowed path, such as
  `/etc/hostname` or under `/dev`, including one that the engine's own configuration (`containers.conf`) adds.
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
  - `openspec --version` prints the version that the host side passes in. The clone is of the remote's default branch,
    so its `.openspec-version` can differ on a pull request that bumps the version.
  - No variable in the environment holds the proxy sentinel (see the proxy start below).
  - `COPILOT_GITHUB_TOKEN` is set. The host side sets it to a random fake value, because CI holds no Copilot token and
    the smoke test does not run Copilot.
  - Neither token is in a file of the clone (including `.git`), `~/.gitconfig`, `~/.git-credentials`, `~/.config/gh`
    or `~/.copilot`. Without Copilot running, `~/.copilot` stays empty; tasks 1.5 and 2.6 check it after real phases.
- The token search everywhere is `grep -rlFf <(printf '%s\n' "$GH_TOKEN" "$COPILOT_GITHUB_TOKEN")`, so no token is on a
  command line and a hit prints only the file name.
- On the host it sets an `EXIT` trap that removes its kept container before it starts it, so a failed check leaves no
  container. The container name is `agent-container-smoke-` with a random suffix, so the trap cannot remove an unrelated
  container and the README can name the prefix for a smoke test that got SIGKILL. The trap also removes the temporary
  files. It runs with `--keep`, then runs a second command with `--attach` and checks that it sees a marker file the
  first one wrote in the clone. It searches the captured output for both tokens as above. `<engine> logs` holds only the
  output of PID 1 (`sleep`), so it is not searched. With a fake token, so the real one stays off every command line, it
  also passes the token as the repository (alone and as `owner/<token>`), `--keep` and `--attach` argument, and a fake
  Copilot token as the repository, `--keep` and `--attach` argument, and checks that `run.sh` refuses each one without
  printing it.
- The proxy start: after the first start has built the image, the host side runs one more short start whose only
  checks are the sentinel and that `COPILOT_GITHUB_TOKEN`, which it sets to empty for this start, is not set in the
  container. For it, it sets `HTTP_PROXY`, `HTTPS_PROXY` and their lower-case forms to a URL with a random
  sentinel password. On Docker it points `DOCKER_CONFIG` at a temporary copy of the user's Docker configuration
  directory whose `config.json` is replaced by one with only the same proxies. The replaced file drops the
  `currentContext`, so the script pins the active context with `DOCKER_CONTEXT`, unless `DOCKER_HOST` is set, which
  `DOCKER_CONTEXT` would override. On Podman it points
  `CONTAINERS_CONF_OVERRIDE` at a temporary `containers.conf` with `env_host = true` and the sentinel in `env`. The
  temporary files are removed by the `EXIT` trap, because the Docker copy can hold registry credentials. The image is
  cached by then, so the fake proxy does not reach the build. The implementation confirms on both engines that this
  build uses only the cache, and that on Podman `--env-host=false` keeps the host's variables out despite
  `env_host = true`, `--unsetenv-all` removes the sentinel of the `env` entry, and a working `PATH` remains. A leaked proxy also makes the clone fail, which fails the start as well.
- Each check prints its name and result. The script exits on the first failure, with that check's non-zero exit code.
- A push needs a token that can write, which CI does not hold. The push and the commit identity are verified by hand
  in the implementation, against the eval sandbox.

### CI workflow

- `.github/workflows/agent-container.yml` runs on `pull_request` with `paths: [agent-container/**, .openspec-version,
  .github/workflows/agent-container.yml]`. `.openspec-version` is a build input of the image. It runs no branch
  filter, so it names no default branch.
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
- [The Copilot token cannot be limited to repositories: "Copilot Requests" needs "Public repositories" access] → It gets
  no other permission and a short expiry, so a leak spends the user's Copilot requests and reads public repositories,
  nothing more. A run without it passes only `GH_TOKEN`.
- [The agent can read the token and print it or commit it] → No mechanism inside the container can prevent this. The
  token's scope and expiry limit the damage, and GitHub push protection blocks known token formats in a push.
- [An engine API or other service on the host's network accepts requests without authentication] → Open egress reaches
  it, and a Docker API there would let the agent start a container with host mounts. The smoke test cannot rule it
  out. The ADR and the README name it as a host prerequisite: no unauthenticated engine API reachable from the
  container's network. On a cloud VM the same holds for the metadata endpoint (`169.254.169.254`): IMDSv2 hands out
  its session token to an unauthenticated PUT, so a token requirement does not stop the agent from taking the VM's
  credentials. The prerequisite is that the endpoint is not reachable from the container.
- [A runaway command, such as a fork bomb or a full disk, exhausts the host] → The container has no process, memory
  or disk limit. No criterion of Story #32 asks for one, so the ADR records it as a known limit, and a later change
  can add `--pids-limit` and `--memory`.
- [Engine configuration that the user sets, such as a Podman `containers.conf` with mounts, exposes host files] → It
  is the user's own configuration on their own machine, and the smoke test fails on any mount that `<engine> inspect`
  lists. The ADR records it as a known limit: the isolation holds for the engine's default configuration.
- [The copied run directory runs agent code or discloses host files on the host] → The agent controls its `.git`,
  symlinks and editor files. The caller reads git state inside the container and treats the copy as data (see Start).
  The eval runner (#120) owns a safe copy-out.
- [`<engine> inspect` shows the token while a container exists] → Only the host user can run it, and that user passed
  the token. `run.sh` removes its container on exit, and a caller removes a kept one right after copying out.
- [A kept container, or one whose `run.sh` got SIGKILL, keeps running with the token] → It holds only `sleep`, and
  `<engine> ps -a --filter label=agent-container=run` lists a non-kept one for removal, and the caller removes a kept
  one by its name.
- [A Copilot CLI update starts writing the token into `~/.copilot`] → A host test of Copilot CLI 1.0.129 with
  `GH_TOKEN`, a fresh `COPILOT_HOME` and a shell command whose output holds no token found the token in none of its
  files. The token the agent itself prints ends up in the session state; that is the risk above, not this one. Tasks 1.5
  and 2.6 (with both tokens) repeat it in the container and fail the change if a token is found. The CI smoke test
  cannot run Copilot, so a Renovate bump of the Copilot image is checked by the eval runner (#120), which can search
  `~/.copilot` before every copy-out.
- [Copilot asks to trust the folder on first start, which an empty `~/.copilot` makes every start] → The
  implementation checks it and, if needed, preseeds the trusted folder in the image.
- [The CI smoke test does not test Copilot or a push] → The hand verification covers both once, including a resumed
  session across two phases, and the eval runner (#120) exercises them on every run.
- [Rootless Podman on the CI runner may need setup] → The first workflow run shows it; the fix stays in the workflow.

## Migration Plan

- Additive: no existing workflow or file depends on the container. Rollback is reverting the change.
