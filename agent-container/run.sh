#!/usr/bin/env bash
# Starts Copilot CLI with full permissions in an isolated container. See docs/decisions/0003-run-copilot-in-an-isolated-container.md.
set -euo pipefail

script_dir=${BASH_SOURCE[0]}
if [[ $script_dir == */* ]]; then script_dir=${script_dir%/*}; else script_dir=.; fi
script_dir=$(cd "$script_dir" && pwd)
image=agent-container
work_dir=/home/node/work

usage() {
  cat >&2 <<'EOF'
usage: run.sh [--keep <name>] [--exec] <owner/repo> [-- <args>]
       run.sh --attach <name> [--exec] [-- <args>]

  GH_TOKEN          token for git and gh, and for Copilot without COPILOT_GITHUB_TOKEN
                    (required, except with --attach)
  COPILOT_GITHUB_TOKEN  optional token with "Copilot Requests" for Copilot
  CONTAINER_ENGINE  podman or docker (default: podman if installed, else docker)
  --keep <name>     keep the container running after the run, under <name>
  --attach <name>   run a phase in the kept container <name>
  --exec            run <args> as a command in the clone instead of copilot
EOF
  exit 2
}

log() {
  echo "run.sh: $*" >&2
}

die() {
  log "error: $*"
  exit 1
}

keep_name=
attach_name=
exec_mode=false
repo=
while (($#)); do
  case $1 in
    --keep) [[ $# -ge 2 ]] || usage; keep_name=$2; shift 2 ;;
    --attach) [[ $# -ge 2 ]] || usage; attach_name=$2; shift 2 ;;
    --exec) exec_mode=true; shift ;;
    --) shift; break ;;
    -*) usage ;;
    *) [[ -z $repo ]] || usage; repo=$1; shift ;;
  esac
done
forwarded_args=("$@")

# Checked first: the errors below echo the arguments, and a container name would show the token in every 'ps'.
for arg in "$repo" "$keep_name" "$attach_name"; do
  for token in "${GH_TOKEN:-}" "${COPILOT_GITHUB_TOKEN:-}"; do
    [[ -z $token || $arg != *"$token"* ]] || die "a token was passed as an argument: pass it only in its variable"
  done
done

if [[ -n $attach_name ]]; then
  [[ -z $repo && -z $keep_name ]] || usage
else
  [[ -n $repo ]] || usage
  [[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || die "repository must be <owner/repo>, got: $repo"
  [[ -n ${GH_TOKEN:-} ]] || die "GH_TOKEN is not set or empty"
fi
if $exec_mode && ((${#forwarded_args[@]} == 0)); then
  usage
fi
if [[ -n $keep_name ]]; then
  [[ $keep_name =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]] || die "invalid container name: $keep_name"
fi

if [[ -n ${CONTAINER_ENGINE:-} ]]; then
  engine=$CONTAINER_ENGINE
elif command -v podman >/dev/null; then
  engine=podman
elif command -v docker >/dev/null; then
  engine=docker
else
  die "neither podman nor docker is installed"
fi
command -v "$engine" >/dev/null || die "container engine not found: $engine"
case $(basename "$engine") in
  podman | docker) ;;
  *) die "unsupported container engine: $engine (podman or docker)" ;;
esac

# Runs a command in the background and waits for it, so a trapped signal interrupts the wait at once.
# With </dev/null for the phases that must not read stdin, and <&0 for the ones that must.
run_in_background() {
  "$@" <&0 &
  local pid=$! status=0
  wait "$pid" || status=$?
  return "$status"
}

run_in_container() {
  local container_name=$1 container_repo=$2
  local exec_args=(exec -i -w "$work_dir/${container_repo#*/}")
  local command=(copilot --allow-all ${forwarded_args[@]+"${forwarded_args[@]}"})
  if $exec_mode; then
    command=(${forwarded_args[@]+"${forwarded_args[@]}"})
  fi
  if [[ -t 0 && -t 1 ]]; then
    exec_args+=(-t)
    "$engine" "${exec_args[@]}" "$container_name" "${command[@]}"
  else
    run_in_background "$engine" "${exec_args[@]}" "$container_name" "${command[@]}"
  fi
}

if [[ -n $attach_name ]]; then
  inspected=$("$engine" container inspect --format \
    '{{.State.Running}}|{{index .Config.Labels "agent-container"}}|{{index .Config.Labels "agent-container.repo"}}' \
    "$attach_name" 2>/dev/null) || die "no container named $attach_name"
  # IFS is Bash's field separator: read splits the inspect output at the '|'.
  IFS='|' read -r running kind container_repo <<<"$inspected"
  [[ $running == true ]] || die "container $attach_name is not running"
  [[ $kind == kept ]] || die "container $attach_name lacks the label agent-container=kept"
  [[ -n $container_repo ]] || die "container $attach_name lacks the label agent-container.repo"
  run_in_container "$attach_name" "$container_repo"
  exit $?
fi

if [[ -n $keep_name ]] && "$engine" container inspect "$keep_name" >/dev/null 2>&1; then
  die "a container named $keep_name already exists"
fi

attempt=$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')
container_name=${keep_name:-agent-container-$attempt}
cleanup_armed=true

# shellcheck disable=SC2329 # invoked by the EXIT trap
remove_own_container() {
  $cleanup_armed || return 0
  local ids
  ids=$("$engine" ps -aq --filter "label=agent-container.attempt=$attempt" 2>/dev/null) || return 0
  if [[ -n $ids ]]; then
    # shellcheck disable=SC2086 # ids are engine-generated hex ids
    "$engine" rm -f $ids >/dev/null 2>&1 || true
  fi
}
trap remove_own_container EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

if [[ $(basename "$engine") == podman ]]; then
  # The remote client has no --env-host and never applies env_host, so the option is left out there.
  service_is_remote=$("$engine" info --format '{{.Host.ServiceIsRemote}}' 2>/dev/null) \
    || die "cannot tell whether Podman runs remotely: '$engine info' failed"
fi

proxy_vars=(HTTP_PROXY HTTPS_PROXY FTP_PROXY NO_PROXY ALL_PROXY http_proxy https_proxy ftp_proxy no_proxy all_proxy)
# The build runs third-party install scripts, so it gets no host proxy either: Podman forwards the proxy variables
# by default, and Docker passes the proxies of ~/.docker/config.json unless a build argument sets them.
build_args=()
if [[ $(basename "$engine") == podman ]]; then
  build_args+=(--http-proxy=false)
else
  for proxy in "${proxy_vars[@]}"; do
    build_args+=(--build-arg "$proxy=")
  done
fi

log "building the image (cached layers are reused)"
build_log=$(mktemp)
iid_file=$(mktemp)
"$engine" build --quiet -f "$script_dir/Containerfile" --iidfile "$iid_file" "${build_args[@]}" \
  --build-arg "OPENSPEC_VERSION=$(<"$script_dir/../.openspec-version")" \
  -t "$image" "$script_dir" >"$build_log" 2>&1 || { cat "$build_log" >&2; rm -f "$build_log" "$iid_file"; die "image build failed"; }
# The tag is shared by concurrent starts, so everything below uses the ID of the image this start built.
image_id=$(<"$iid_file")
rm -f "$build_log" "$iid_file"

run_args=(run --detach --name "$container_name"
  --cap-drop=ALL --security-opt=no-new-privileges
  --label "agent-container=$([[ -n $keep_name ]] && echo kept || echo run)"
  --label "agent-container.repo=$repo"
  --label "agent-container.attempt=$attempt"
  -e GH_TOKEN)
[[ -z ${COPILOT_GITHUB_TOKEN:-} ]] || run_args+=(-e COPILOT_GITHUB_TOKEN)
if [[ $(basename "$engine") == podman ]]; then
  # No host proxy variables, and none from containers.conf either: --env-host=false beats env_host = true there,
  # --unsetenv-all drops the env entries and the defaults, and the image's own variables are added back.
  run_args+=(--http-proxy=false --unsetenv-all)
  [[ $service_is_remote == true ]] || run_args+=(--env-host=false)
  while IFS= read -r image_env; do
    [[ -n $image_env ]] && run_args+=(-e "$image_env")
  done < <("$engine" image inspect --format '{{range .Config.Env}}{{println .}}{{end}}' "$image_id")
else
  for proxy in "${proxy_vars[@]}"; do
    run_args+=(-e "$proxy=")
  done
fi

"$engine" "${run_args[@]}" "$image_id" >/dev/null

log "preparing the clone of $repo in the container"
run_in_background "$engine" exec -w "$work_dir" "$container_name" prepare.sh "$repo" </dev/null
if [[ -n $keep_name ]]; then
  cleanup_armed=false
  log "the container $container_name is kept: remove it with '$engine rm -f $container_name'"
fi

if $exec_mode; then
  log "running the command in the clone"
else
  log "starting Copilot"
fi
status=0
run_in_container "$container_name" "$repo" || status=$?
exit "$status"
