#!/usr/bin/env bash
# Proves the isolation of agent-container/run.sh. Needs GH_TOKEN (read access to the repository) and a container engine.
# Usage: smoke-test.sh [<owner/repo>]   (default: the repository of the origin remote)
set -euo pipefail

script_dir=${BASH_SOURCE[0]}
if [[ $script_dir == */* ]]; then script_dir=${script_dir%/*}; else script_dir=.; fi
script_dir=$(cd "$script_dir" && pwd)
run_sh=$script_dir/run.sh
repo=${1:-$(git -C "$script_dir" remote get-url origin | sed -E 's#^(https://github.com/|git@github.com:)##; s#\.git$##')}
[[ -n ${GH_TOKEN:-} ]] || { echo "smoke-test.sh: GH_TOKEN is not set or empty" >&2; exit 1; }

engine=${CONTAINER_ENGINE:-}
if [[ -z $engine ]]; then
  if command -v podman >/dev/null; then engine=podman; else engine=docker; fi
fi
export CONTAINER_ENGINE=$engine

suffix=$(od -An -N6 -tx1 /dev/urandom | tr -d ' \n')
name=agent-container-smoke-$suffix
planted=.agent-container-smoke-$suffix
planted_path=$HOME/$planted
sentinel=sentinel-$suffix
tmp_dir=$(mktemp -d)

cleanup() {
  "$engine" rm -f "$name" >/dev/null 2>&1 || true
  "$engine" rm -f "$name-proxy" >/dev/null 2>&1 || true
  rm -rf "$tmp_dir"
  rm -f "$planted_path"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

pass() { echo "ok   $1"; }
fail() {
  echo "FAIL $1" >&2
  shift
  (($#)) && printf '     %s\n' "$@" >&2
  exit "${FAIL_CODE:-1}"
}

openspec_version=$(<"$script_dir/../.openspec-version")
: >"$planted_path"

# The token is never on a command line: it reaches the container only through run.sh's environment.
in_container_checks=$(cat <<'CHECKS'
set -u
fail() { echo "FAIL $1"; shift; for line in "$@"; do echo "     $line"; done; exit 1; }
pass() { echo "ok   $1"; }

bad_mounts=$(awk '{print $5}' /proc/self/mountinfo | grep -vE '^(/|/proc|/proc/.*|/sys|/sys/.*|/dev|/dev/.*|/etc/hosts|/etc/resolv.conf|/etc/hostname|/run/.containerenv)$' || true)
[ -z "$bad_mounts" ] || fail "no extra mount in the container" $bad_mounts
pass "no extra mount in the container"

hit=$(find / \( -path /proc -o -path /sys \) -prune -o -name "$PLANTED" -print 2>/dev/null | head -1)
[ -z "$hit" ] || fail "planted host file is not visible" "$hit"
pass "planted host file is not visible"

[ ! -e "$HOME/.ssh" ] && [ -z "$(find / \( -path /proc -o -path /sys \) -prune -o -name 'id_*' -path '*/.ssh/*' -print 2>/dev/null | head -1)" ] \
  && [ -z "${SSH_AUTH_SOCK:-}" ] || fail "no SSH keys and no SSH agent"
pass "no SSH keys and no SSH agent"

[ -z "$(find / \( -path /proc -o -path /sys \) -prune -o -name hosts.yml -path '*/gh/*' -print 2>/dev/null | head -1)" ] \
  || fail "no gh login file"
pass "no gh login file"

sockets=$(find / \( -path /proc -o -path /sys \) -prune -o -type s -print 2>/dev/null | head -3)
[ -z "$sockets" ] && [ -z "${DOCKER_HOST:-}" ] && [ -z "${CONTAINER_HOST:-}" ] || fail "no engine socket" $sockets
pass "no engine socket"

for field in CapBnd CapPrm CapEff CapAmb; do
  value=$(awk -v f="$field:" '$1 == f {print $2}' /proc/self/status)
  [ "$value" = 0000000000000000 ] || fail "capability set $field is empty" "$field=$value"
done
[ "$(awk '$1 == "NoNewPrivs:" {print $2}' /proc/self/status)" = 1 ] || fail "NoNewPrivs is 1"
pass "no capabilities and NoNewPrivs is 1"

git rev-parse --verify HEAD >/dev/null 2>&1 || fail "the clone has a commit"
pass "the clone has a commit"

[ "$(openspec --version)" = "$OPENSPEC_EXPECTED" ] || fail "openspec version is $OPENSPEC_EXPECTED"
pass "openspec version is $OPENSPEC_EXPECTED"

holders=$(grep -rlFf <(printf '%s\n' "$GH_TOKEN") "$PWD" "$HOME" --exclude-dir=.npm-global 2>/dev/null || true)
[ -z "$holders" ] || fail "the token is in no file of the clone or the home directory" $holders
pass "the token is in no file of the clone or the home directory"
CHECKS
)

output=$(
  "$run_sh" --keep "$name" --exec "$repo" -- env PLANTED="$planted" OPENSPEC_EXPECTED="$openspec_version" \
    bash -c "touch marker; $in_container_checks" 2>&1
) || status=$?
masked_output=${output//"$GH_TOKEN"/<token>}
if [[ ${status:-0} -ne 0 ]]; then
  echo "$masked_output" >&2
  FAIL_CODE=${status} fail "in-container checks"
fi
echo "$masked_output" | grep -E '^(ok|FAIL|     )' || true

if [[ $output == *"$GH_TOKEN"* ]]; then
  fail "the token is not in run.sh's output"
fi
pass "the token is not in run.sh's output"

# A fake token, so the real one never reaches a command line, and no engine, so a broken guard starts no container.
fake_token=github_pat_fake_$suffix
misuse() { GH_TOKEN=$fake_token CONTAINER_ENGINE=/nonexistent/podman "$run_sh" "$@" 2>&1 </dev/null; }
misuse_output=$(
  misuse "$fake_token"
  misuse "owner/$fake_token"
  misuse --keep "$fake_token" "$repo"
  misuse --attach "$fake_token" --exec -- true
) || true
if [[ $(grep -c 'the token was passed as an argument' <<<"$misuse_output") != 4 || $misuse_output == *"$fake_token"* ]]; then
  fail "run.sh refuses the token as an argument" "$misuse_output"
fi
pass "run.sh refuses the token as an argument"

mounts=$("$engine" inspect --format '{{range .Mounts}}{{.Source}}:{{.Destination}} {{end}}' "$name")
[[ -z ${mounts// /} ]] || fail "$engine inspect lists no mount" "$mounts"
pass "$engine inspect lists no mount"

# --attach finds the kept clone, needs no host token and keeps the container.
attached=$(env -u GH_TOKEN "$run_sh" --attach "$name" --exec -- ls marker) || fail "--attach sees the kept clone" "$attached"
[[ $attached == marker ]] || fail "--attach sees the kept clone" "$attached"
pass "--attach sees the kept clone"

# No proxy password of the host or the engine configuration reaches the container.
proxy_url=http://user:$sentinel@proxy.invalid:3128
if [[ $(basename "$engine") == docker ]]; then
  # The copied config is replaced, so pin the active context: DOCKER_CONTEXT overrides its currentContext.
  if docker_context=$(docker context show 2>/dev/null); then export DOCKER_CONTEXT=$docker_context; fi
  docker_config=${DOCKER_CONFIG:-$HOME/.docker}
  mkdir -p "$tmp_dir/docker"
  [[ -d $docker_config ]] && cp -R "$docker_config/." "$tmp_dir/docker/" 2>/dev/null || true
  rm -f "$tmp_dir/docker/config.json"
  printf '{"proxies":{"default":{"httpProxy":"%s","httpsProxy":"%s"}}}\n' "$proxy_url" "$proxy_url" >"$tmp_dir/docker/config.json"
  export DOCKER_CONFIG=$tmp_dir/docker
else
  printf '[containers]\nenv_host = true\nenv = ["SMOKE_SENTINEL=%s"]\n' "$sentinel" >"$tmp_dir/containers.conf"
  export CONTAINERS_CONF_OVERRIDE=$tmp_dir/containers.conf
fi
proxy_output=$(
  HTTP_PROXY=$proxy_url HTTPS_PROXY=$proxy_url http_proxy=$proxy_url https_proxy=$proxy_url \
    "$run_sh" --keep "$name-proxy" --exec "$repo" -- env 2>&1
) || fail "the start works with proxy settings on the host" "${proxy_output//"$GH_TOKEN"/<token>}"
if grep -qF -- "$sentinel" <<<"$proxy_output"; then
  fail "no host proxy setting reaches the container"
fi
pass "no host proxy setting reaches the container"

echo "smoke test passed on $engine"
