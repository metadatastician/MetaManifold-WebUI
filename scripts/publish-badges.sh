#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
# Publish the badge endpoint JSONs to the governance-badges orphan branch via
# the GitHub API, so the commit carries GitHub's web-flow signature and is
# "verified" — a local `git push` of a GITHUB_TOKEN commit is unsigned and is
# rejected by the estate ruleset on refs/heads/governance-badges.
#
# Usage: publish-badges.sh <dir-with-json-files>  (env: GH_TOKEN)
set -euo pipefail

out="${1:?usage: publish-badges.sh <dir>}"
repo="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY not set}"
ref="refs/heads/governance-badges"
api="https://api.github.com/repos/$repo"
auth="Authorization: Bearer $GH_TOKEN"

cd "$out"

# Build a tree from the directory contents.
tree_entries=()
for f in $(find . -type f | sed 's|^\./||' | sort); do
  blob=$(curl -sS -H "$auth" -H 'Content-Type: application/json' \
    -d "$(jq -n --arg c "$(cat "$f")" '{content: $c, encoding: "utf-8"}')" \
    "$api/git/blobs" | jq -r '.sha')
  tree_entries+=("$(jq -n --arg p "$f" --arg s "$blob" '{path: $p, mode: "100644", type: "blob", sha: $s}')")
done
tree=$(jq -n --argjson entries "$(printf '%s\n' "${tree_entries[@]}" | jq -s '.')" '{tree: $entries}' \
  | curl -sS -H "$auth" -H 'Content-Type: application/json' -d @- "$api/git/trees" | jq -r '.sha')

# Existing head becomes the parent (the branch is an orphan of one commit
# chain; force-updating keeps it to a single tip).
parent=$(curl -sS -H "$auth" "$api/git/$ref" | jq -r '.object.sha // empty')
parents=()
[ -n "$parent" ] && parents=("$parent")

commit_payload=$(jq -n --arg t "$tree" --arg m "badges: ${GITHUB_SHA:-manual}" \
  --argjson p "$(printf '%s\n' "${parents[@]:-}" | jq -R . | jq -s 'map(select(. != ""))')" \
  '{message: $m, tree: $t, parents: $p}')
commit=$(curl -sS -H "$auth" -H 'Content-Type: application/json' -d "$commit_payload" \
  "$api/git/commits" | jq -r '.sha')

# Create or force-update the ref.
if [ -n "$parent" ]; then
  curl -sS -X PATCH -H "$auth" -H 'Content-Type: application/json' \
    -d "{\"sha\": \"$commit\", \"force\": true}" "$api/git/$ref" >/dev/null
else
  curl -sS -X POST -H "$auth" -H 'Content-Type: application/json' \
    -d "{\"ref\": \"$ref\", \"sha\": \"$commit\"}" "$api/git/refs" >/dev/null
fi

echo "published badge endpoints for ${GITHUB_SHA:-manual} as $commit (web-flow signed)"
