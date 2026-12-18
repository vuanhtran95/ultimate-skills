#!/bin/sh
# Usage: scan.sh <branch | part of a branch name> [repo-path]
# Read-only apart from `git fetch --prune`. For every local or remote branch
# whose name contains the argument (and any worktree folder named like it),
# prints: worktree, dirty files, notes in qa/work, processes running inside
# the worktree, PRs with state and head sha, local commits that are in no PR
# head and not on main (they would be lost), unpushed commits, stashes.
set -u
PAT=${1:?usage: scan.sh <branch> [repo-path]}
REPO=${2:-$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null | sed 's#/\.git$##')}
[ -n "$REPO" ] && [ -d "$REPO" ] || { echo "ERROR: repo not found; pass it as the 2nd argument"; exit 1; }
G() { git -C "$REPO" "$@"; }
MAIN_WT=$(G worktree list --porcelain | awk '/^worktree /{print substr($0,10); exit}')
WS=$(dirname "$MAIN_WT")
echo "repo: $REPO"
echo "main_worktree: $MAIN_WT (on $(git -C "$MAIN_WT" branch --show-current))"
G fetch --prune origin >/dev/null 2>&1 && echo "fetch: ok (pruned)" || echo "fetch: FAILED"

WTS=$(G worktree list --porcelain | awk '/^worktree /{p=substr($0,10)} /^branch /{b=$2; sub("refs/heads/","",b); print b"\t"p}')
LOCALS=$(G for-each-ref --format='%(refname:short)' refs/heads | grep -i -F -- "$PAT")
BY_DIR=$(printf '%s\n' "$WTS" | awk -F'\t' -v k="$PAT" '{n=split($2,a,"/"); if (tolower(a[n])==tolower(k)) print $1}')
REMOTES=$(G for-each-ref --format='%(refname:short)' refs/remotes/origin | grep -i -F -- "$PAT" | sed 's#^origin/##')
ALL=$(printf '%s\n%s\n%s\n' "$LOCALS" "$BY_DIR" "$REMOTES" | grep -v -x -e '' -e main -e origin -e HEAD | sort -u)
[ -z "$ALL" ] && { echo "branches: none for $PAT"; exit 0; }

for B in $ALL; do
  echo; echo "=== branch: $B"
  LOCAL=no; G show-ref -q --verify "refs/heads/$B" && LOCAL=yes
  REMOTE=no; G show-ref -q --verify "refs/remotes/origin/$B" && REMOTE=yes
  echo "local: $LOCAL"
  echo "remote_branch: $REMOTE"
  WT=$(printf '%s\n' "$WTS" | awk -F'\t' -v b="$B" '$1==b{print $2}')
  echo "worktree: ${WT:-none}"
  [ -n "$WT" ] && [ "$WT" = "$MAIN_WT" ] && echo "WARNING: checked out in the main checkout"
  if [ -n "$WT" ] && [ -d "$WT" ]; then
    DIRTY=$(git -C "$WT" status --porcelain 2>/dev/null)
    echo "dirty_files: $(printf '%s' "$DIRTY" | grep -c .)"
    [ -n "$DIRTY" ] && printf '%s\n' "$DIRTY" | head -20 | sed 's/^/  /'
    PIDS=$({ lsof -d cwd -Fpn 2>/dev/null | awk -v w="$WT" '/^p/{p=substr($0,2)} /^n/{if (index(substr($0,2),w)==1) print p}'; pgrep -f "$WT" 2>/dev/null; } | sort -u)
    for P in $PIDS; do
      [ "$P" = "$$" ] && continue
      CMD=$(ps -o command= -p "$P" 2>/dev/null | cut -c1-120)
      case "$CMD" in ''|*scan.sh*|lsof*|ps\ *|awk*|sort*) continue;; esac
      echo "process: $P $CMD"
    done
  fi
  SLUG=${B##*/}
  for N in "$SLUG" "${WT##*/}"; do
    [ -n "$N" ] && [ -d "$WS/qa/work/$N" ] && echo "notes: $WS/qa/work/$N"
  done | sort -u
  HEAD_SHA=
  if [ "$LOCAL" = yes ]; then
    HEAD_SHA=$(G rev-parse "refs/heads/$B")
    echo "local_head: $(G rev-parse --short=10 "$HEAD_SHA")"
    [ "$REMOTE" = yes ] && echo "unpushed_commits: $(G rev-list --count "origin/$B..refs/heads/$B")"
    G merge-base --is-ancestor "$HEAD_SHA" origin/main && A=yes || A=no
    echo "in_origin_main_by_ancestry: $A"
  fi
  if PRS=$(cd "$REPO" && gh pr list --head "$B" --state all --json number,state,headRefOid,mergedAt,url \
      --jq '.[] | "\(.number) \(.state) \(.headRefOid) \(.mergedAt // "-") \(.url)"' 2>/dev/null); then
    [ -z "$PRS" ] && echo "prs: none"
    printf '%s\n' "$PRS" | while read -r N ST SHA MA URL; do
      [ -n "$N" ] || continue
      echo "pr: #$N state=$ST head=$(printf %.10s "$SHA") merged_at=$MA $URL"
      [ -n "$HEAD_SHA" ] || continue
      G cat-file -e "$SHA^{commit}" 2>/dev/null || G fetch -q origin "pull/$N/head" 2>/dev/null
      echo "commits_not_in_pr_$N: $(G rev-list --count "$HEAD_SHA" --not "$SHA" origin/main 2>/dev/null || echo '?')"
    done
  else
    echo "prs: gh FAILED"
  fi
  G stash list --format='%gd %gs' | grep -F -- "$B" | sed 's/^/stash: /'
done
echo; echo "=== all worktrees"; G worktree list
