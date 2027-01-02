---
status: accepted
date: 2027-01-01
---

# Run Copilot in an isolated container

## Context and Problem Statement

Copilot CLI with `--allow-all` allows every tool, path and URL. An agent that makes a mistake, such as a wrong `rm`, a
`git push` to the wrong remote or a read of `~/.ssh`, then acts with the full rights of the developer's user. The same
holds for the agent runs of the evals in [ADR 0002](0002-evaluate-skills-with-evals.md), which requires every run to
execute in an isolated container (Story #32).

How does this repository run Copilot with full permissions, for a developer and for the eval runner, so that it sees no
host file or credential except up to two tokens that the caller passes in?

## Decision Drivers

- The agent must see no host file, SSH key, `gh` login or engine socket.
- The same start serves a developer and the eval runner, with phases that share one session.
- The isolation must be proven on every change to it, not assumed.
- Simple to install: no guest image and no account.

## Considered Options

- A hardened container on rootless Podman, or on Docker
- A full VM (Lima, QEMU)
- Docker Sandboxes (`sbx`)
- `agent-vm`
- Copilot CLI `--sandbox`
- gVisor or the Podman `krun` runtime
- Mount the host checkout into the container

## Decision Outcome

Chosen option: "A hardened container on rootless Podman, or on Docker", because it stops every path that Story #32
names, needs only an engine that most developers have, and can be tested in CI.

`agent-container/run.sh` starts it:

- The image pins Node and the Copilot CLI by digest and installs the OpenSpec CLI at the version of
  `.openspec-version`. Renovate updates both images.
- The container mounts no host path, drops all capabilities, sets `no-new-privileges` and gets no engine socket. It
  clones the repository inside with the token that `run.sh` takes from `GH_TOKEN`. Changes leave by `git push`. An
  optional second token, `COPILOT_GITHUB_TOKEN`, lets Copilot run when `GH_TOKEN` has no "Copilot Requests", which
  GitHub grants only with read-only access to public repositories. Git and `gh` use only `GH_TOKEN`.
- Podman is preferred, because an escape then lands as the host user and there is no daemon socket. Podman runs without
  the host's proxy variables and environment, and Docker has its injected proxy variables set empty.
- `--keep <name>` keeps the container, and `--attach <name>` runs further phases in it, so a session carries over with
  `--resume`.
- The Copilot folder trust is preseeded for `/home/node/work`, so neither the interactive start nor `-p` prompts.

### Security boundary

The container shares the host's kernel and mounts no host path. What it stops:

- A read or write of host files, including `~/.ssh` and the host's `gh` login.
- A start of another container through an engine socket, and a gain of capabilities.
- A write to `.git/config` or `.git/hooks` that the host would run later, because no checkout is mounted.

### Known limits

- **Kernel escapes:** a kernel or runtime exploit escapes the container. Rootless Podman limits the escape to the host
  user; rootful Docker lands as root, which is why `run.sh` prefers Podman.
- **Open egress:** the agent reaches every host. That includes an engine API that the host exposes on the network
  without authentication, which would let the agent start a container with host mounts, and the metadata endpoint of a
  cloud VM (`169.254.169.254`), whose IMDSv2 session token an unauthenticated PUT hands out. Host prerequisite: neither
  is reachable from the container's network.
- **No resource limits:** no process, memory or disk limit, so a fork bomb or a full disk can exhaust the host. A later
  change can add `--pids-limit` and `--memory`.
- **The user's engine configuration:** a Podman `containers.conf` with mounts exposes host files. The isolation holds
  for the engine's default configuration, and the smoke test fails on a mount that `inspect` lists.
- **The tokens are readable by the agent:** it can print or commit them. No mechanism inside the container prevents
  that. A fine-grained token limited to the needed repositories with a short expiry limits the damage, and GitHub push
  protection blocks known token formats. The Copilot token cannot be limited to repositories, so it gets no other
  permission.
- **The tokens show in `inspect`:** `<engine> inspect` shows them while the container exists. Only the host user can run
  it. A container whose `run.sh` got SIGKILL keeps running with the tokens; its label makes it findable.
- **The copied run directory is untrusted:** the agent controls its `.git`, symlinks and editor files. A `git` command
  or an editor on the host, or a reader that follows a symlink, could run its code or read host files. Read the git
  state with `run.sh --attach <name> --exec` inside the container. The eval runner (#120) owns a safe copy-out.
- **A proxy is not supported:** the proxy settings are cleared, so a host that needs a proxy to reach GitHub fails the
  clone loudly.
- **Remote Podman client:** macOS and Windows outside WSL2 use it, and it has no `--env-host`. `run.sh` probes for it
  and leaves the option out. Only Linux is tested, through `podman system service` and `CONTAINER_HOST`; a real macOS
  or Windows host is not.

### Consequences

- Good, because the agent sees no host file or credential, and CI proves it for both engines on every change.
- Good, because one start serves a developer and the eval runner, with phases that resume one session on any model.
- Bad, because the shared kernel is a weaker boundary than a VM.
- Bad, because the known limits above remain.

### Confirmation

`agent-container/smoke-test.sh` checks mounts, a planted host file, SSH and `gh` credentials, sockets, capabilities, the
clone, the OpenSpec version, the tokens at rest and in the output, a token passed as an argument, `--attach`, and the
proxy and environment leaks. The workflow `.github/workflows/agent-container.yml` runs it on Podman and Docker for every
pull request that changes the container. Each check was shown to fail when its isolation is broken on purpose.

## Pros and Cons of the Options

### A hardened container on rootless Podman, or on Docker

- Good, because it needs only an engine and starts in seconds.
- Good, because it runs in CI.
- Bad, because the kernel is shared.

### A full VM (Lima, QEMU)

- Good, because it is the strongest boundary.
- Bad, because it needs a guest image, provisioning and a share setup, and boots for every eval run.

### Docker Sandboxes (`sbx`)

- Good, because it is a microVM with Copilot support.
- Bad, because on Linux it supports only Ubuntu 24.04 or later, needs a Docker account, sends telemetry, and forwards
  the SSH agent by default.

### `agent-vm`

- Good, because it is a Lima VM per project.
- Bad, because it has no Copilot integration and makes `.git` read-only by default.

### Copilot CLI `--sandbox`

- Good, because it is built in.
- Bad, because only shell commands are OS-sandboxed, file edits follow the policy best-effort, and `git` and `gh` use the
  host's login through a proxy. It fails the credential criterion.

### gVisor or the Podman `krun` runtime

- Good, because it gives a stronger kernel boundary with container UX.
- Bad, because it is another dependency and less proven. A later change can add it as an option.

### Mount the host checkout into the container

- Good, because the developer sees the changes at once.
- Bad, because the agent can write `.git/config` or `.git/hooks`, and the next `git status` on the host, including the
  one an editor runs, executes that code as the host user.

## More Information

- Revisit this decision when the shared kernel is no longer acceptable: a VM or Docker Sandboxes is the path.
- [ADR 0002](0002-evaluate-skills-with-evals.md) requires the container, and Story #120 builds the eval runner on
  `--keep` and `--attach`.
- Story #32 and the OpenSpec change `run-copilot-in-isolated-sandbox`.
