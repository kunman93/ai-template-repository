# Proposal

Story: #32

## Why

Copilot CLI with full permissions (`--allow-all`) runs as the developer's OS user. It can read, edit and delete any file
that user can, including `~/.ssh`, the `gh` login and other checkouts. One wrong command reaches the whole machine. ADR
0002 also requires every eval run to execute in an isolated container that holds only the run's credentials, and the
eval runner (#120) cannot start before that container exists.

## What Changes

- New ADR `docs/decisions/0003-run-copilot-in-an-isolated-container.md` (status `accepted`):
  - It compares a full VM, a plain or hardened container, Docker Sandboxes (`sbx`), `agent-vm` and Copilot CLI's own
    `--sandbox`.
  - It chooses a hardened container on rootless Podman, or on Docker where Podman is not installed.
  - It records the security boundary (a shared kernel, and no host mount at all) and the known limits: kernel escapes,
    open egress (including an unauthenticated engine API or a reachable cloud metadata endpoint on the host's network),
    no process, memory or disk limit, engine configuration that the user sets, the tokens the agent can read, `inspect`
    showing the tokens while the container exists, and a copied run directory whose `.git`, symlinks and files the agent
    controls.
  - It names `sbx` or a VM as the path to revisit.
- New directory `agent-container/`:
  - `Containerfile`: an image with Copilot CLI, `git`, `gh`, Node and the OpenSpec CLI, running as a non-root user.
    The base image and the Copilot CLI image are pinned by digest.
  - `run.sh`: builds the image and starts Copilot in a new container.
    - It takes a repository (`owner/repo`) and reads the token from `GH_TOKEN` in the caller's environment, and an
      optional Copilot token from `COPILOT_GITHUB_TOKEN`, because one fine-grained token cannot both run Copilot and
      push to a selected repository.
    - Inside the container, it clones that repository with the token and starts `copilot --allow-all` in the clone,
      interactively or with the given arguments (for example `-p "<prompt>" --no-ask-user`). `--exec` runs a command,
      such as a shell, in the clone instead.
    - It mounts no host path and no engine socket, passes no host proxy setting, drops all capabilities and sets
      `no-new-privileges`.
    - Changes leave only through `git push`.
    - `--keep <name>` keeps the container running after the run. `--attach <name>` runs the next phase in it, with the
      same clone and Copilot session state, so the eval runner (#120) can continue a session on another model. The
      caller copies the run directory out and removes the container itself.
  - `smoke-test.sh`: proves that no host path is mounted (also through `<engine> inspect`), that no host proxy setting
    reaches the container, that a planted host file, the host's `~/.ssh` and `gh` login, any socket and any capability
    are unreachable from the container, that the clone and `--attach` work with the passed token, and that neither token
    appears in the output, the clone or the home directory.
- New workflow `.github/workflows/agent-container.yml`: runs `smoke-test.sh` with Podman and with Docker on pull
  requests that change `agent-container/`, `.openspec-version` (a build input of the image) or the workflow itself. It
  is not part of the required `ci` check.
- `.github/renovate.json`: also updates the image digests in `agent-container/Containerfile`.
- `README.md`: lists `agent-container/`, describes how to create the fine-grained tokens and start Copilot in the
  container, warns that a copied run directory is untrusted, and says that Renovate also updates the container images.

Story criterion 8 asks for a start "with a given repository and a given token" that clones the repository inside the
container. The criterion said "a given directory" until this change's review, and was sharpened because a mounted host
directory would let the agent write `.git/config` or hooks that run on the host at the next `git status`.

## Capabilities

### New Capabilities

- `agent-container`: running Copilot CLI with full permissions in an isolated container that sees no host file or
  credential except the passed-in tokens, how it is started, and how its isolation is proven.

### Modified Capabilities

None. `skill-evals` already requires every eval run to execute in this container; this change provides it. Its
requirements "The run executes in an isolated container" and "The run's token reaches only the sandbox" ask for one
fine-grained token that can write to the sandbox and make Copilot requests, which GitHub does not offer. The eval
runner (#120) revises them when it decides the run's Copilot token.

## Impact

- New files: `docs/decisions/0003-run-copilot-in-an-isolated-container.md`, `agent-container/Containerfile`,
  `agent-container/run.sh`, `agent-container/smoke-test.sh`, `.github/workflows/agent-container.yml`.
- Changed files: `.github/renovate.json`, `README.md`.
- New prerequisite for using the container: Podman or Docker, a fine-grained token with the repository permissions the
  work needs, and one with "Copilot Requests". The rest of the template does not depend on it.
- Repositories created from the template get the container and its workflow too.
