#!/usr/bin/env bash
# Run the exact historical test files against the current committed implementation.
# It is intentionally a replay, not a rewrite of incompatible expectations.
# Usage: replay-historical-tests.sh [historical-ref] [target]
set -euo pipefail
repo="$(git rev-parse --show-toplevel)"
ref="${1:-288f14d}"
target="${2:-js}"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/moonpostman-historical.XXXXXX")"
# git worktree uses an empty child of the private freshly created directory.
checkout="$scratch/checkout"
cleanup() {
  git -C "$repo" worktree remove --force "$checkout" 2>/dev/null || true
  rm -rf -- "$scratch"
}
trap cleanup EXIT
git -C "$repo" worktree add --detach "$checkout" HEAD >&2
git -C "$repo" ls-tree -r --name-only "$ref" | grep -E '(_test|_wbtest)\.mbt$' > "$scratch/tests.txt"
cd "$checkout"
find src -type f \( -name '*_test.mbt' -o -name '*_wbtest.mbt' \) -delete
while IFS= read -r file; do
  mkdir -p "$(dirname "$file")"
  git show "$ref:$file" > "$file"
  test "$(git hash-object "$file")" = "$(git rev-parse "$ref:$file")"
done < "$scratch/tests.txt"
echo "Replaying $(wc -l < "$scratch/tests.txt") exact test files from $(git rev-parse "$ref") on $(git rev-parse HEAD) [$target]" >&2
moon test --target "$target" --deny-warn
