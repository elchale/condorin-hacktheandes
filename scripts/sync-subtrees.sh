#!/usr/bin/env bash
# Pulls the latest main of every source repository into its folder (git subtree, history kept).
# Used by .github/workflows/sync.yml; also runs by hand from the repo root: bash scripts/sync-subtrees.sh
# Network errors from GitHub (e.g. "Error in the HTTP2 framing layer") are retried with backoff, so a
# passing hiccup does not fail the run. Only the fetch touches the network; the merge is local.
set -euo pipefail

SUBTREES=(
  "frontend https://github.com/elchale/condorin-new-front.git"
  "backend https://github.com/elchale/condorin-backend.git"
  "detection https://github.com/sergtello/condorin-detection.git"
)

# HTTP/2 framing errors are the usual transient failure; HTTP/1.1 avoids them.
git config http.version HTTP/1.1

retry() {
  local tries=5 delay=5 n=1
  until "$@"; do
    if [ "$n" -ge "$tries" ]; then
      echo "failed after $tries tries: $*" >&2
      return 1
    fi
    echo "try $n failed, retrying in ${delay}s: $*" >&2
    sleep "$delay"
    n=$((n + 1))
    delay=$((delay * 2))
  done
}

changed=0
for entry in "${SUBTREES[@]}"; do
  read -r prefix url <<<"$entry"
  before=$(git rev-parse HEAD)
  retry git fetch --no-tags "$url" main
  git subtree merge --prefix="$prefix" FETCH_HEAD -m "Sync $prefix from $url"
  if [ "$(git rev-parse HEAD)" != "$before" ]; then
    echo "updated: $prefix"
    changed=1
  else
    echo "up to date: $prefix"
  fi
done
echo "changed=$changed" >> "${GITHUB_OUTPUT:-/dev/null}"
