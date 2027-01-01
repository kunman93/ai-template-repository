#!/usr/bin/env bash
# Runs inside the container: sets up git and gh with the passed GH_TOKEN and clones the repository.
set -euo pipefail

repo=${1:?usage: prepare.sh <owner/repo>}

gh auth setup-git
git config --global user.useConfigOnly true

if user_json=$(gh api user --jq '[.id, .login, (.name // "")] | @tsv' 2>/dev/null); then
  IFS=$'\t' read -r id login name <<<"$user_json"
  git config --global user.name "${name:-$login}"
  git config --global user.email "${id}+${login}@users.noreply.github.com"
fi

git clone "https://github.com/${repo}.git" "/home/node/work/${repo#*/}"
