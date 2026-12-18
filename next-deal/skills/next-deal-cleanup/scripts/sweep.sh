#!/bin/sh
# Usage: sweep.sh [repo-path]
# Read-only. Lists every local branch whose PRs are all merged or closed (none
# open), with its worktree, so it can be offered for cleanup too.
# Output: <states> TAB <branch> TAB <worktree or -> TAB <PR numbers>
set -u
REPO=${1:-$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null | sed 's#/\.git$##')}
cd "$REPO" || exit 1
T=${TMPDIR:-/tmp}/sweep.$$
trap 'rm -f "$T".*' EXIT
gh pr list --state all --limit 200 --json number,state,headRefName \
  --jq '.[] | [.headRefName, .state, (.number|tostring)] | @tsv' > "$T.prs" || { echo "gh FAILED"; exit 1; }
git worktree list --porcelain | awk '/^worktree /{p=substr($0,10)} /^branch /{b=$2; sub("refs/heads/","",b); print b"\t"p}' > "$T.wts"
git for-each-ref --format='%(refname:short)' refs/heads | awk -F'\t' -v P="$T.prs" -v W="$T.wts" '
BEGIN {
  while ((getline l < P) > 0) { split(l, a, "\t"); k = a[1]; st[k] = (k in st) ? st[k] "," a[2] : a[2]; nr[k] = nr[k] " #" a[3] }
  while ((getline l < W) > 0) { split(l, a, "\t"); wt[a[1]] = a[2] }
}
$1 == "main" || !($1 in st) || st[$1] ~ /OPEN/ { next }
{ print st[$1] "\t" $1 "\t" ($1 in wt ? wt[$1] : "-") "\t" substr(nr[$1], 2); n++ }
END { if (!n) print "nothing else to clean (no local branch whose PRs are all merged or closed)" }' | sort
