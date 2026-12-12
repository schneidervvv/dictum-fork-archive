#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
base_ref="${1:-origin/main}"

log() {
  printf '[pr-preflight] %s\n' "$*"
}

cd "$repo_root"

if ! git rev-parse --verify "$base_ref" >/dev/null 2>&1; then
  log "error: base ref '$base_ref' was not found"
  log "hint: fetch the base branch first, or pass an existing ref explicitly"
  exit 2
fi

log "checking whitespace and conflict markers against $base_ref"
git diff --check "$base_ref"...HEAD

bash scripts/ci-checks.sh

log "running Plugin SDK tests"
swift test --package-path dictumPluginSDK

log "preflight complete"
