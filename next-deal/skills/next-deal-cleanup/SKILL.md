---
name: next-deal-cleanup
description: Clean up after finished next-deal work. Give it a PR number or a branch (or run it from the work's worktree). It checks with gh that the PR is merged and that nothing would be lost (uncommitted files, unpushed commits, commits not in the PR, stashes), then removes the git worktree under next-deal/.claude/worktrees/, the local branch and, for a merged PR, the remote branch. The qa/work notes stay where they are. It offers to clean, in one batch, every other worktree whose PR is merged, and suggests follow-ups (unticked task, BrowserStack dry run, local test data, agent-browser sessions, servers it started, stale memory). Use when asked to "clean up PR 8", "PR merged, remove the worktree and branch", "dọn worktree", or "/next-deal-cleanup 8".
argument-hint: "[PR number | branch] (default: the current worktree's branch)"
---

# Clean up finished work

Removes what a piece of work left behind locally (worktree, branches) once its
PR is merged, then lists what else may need cleaning. Invoking this skill
**authorises removing this work's worktree, its local branch, and its remote
branch when its PR is merged and the gate in step 3 passes**. Everything else
needs Vu's OK, and nothing is deleted while it holds work that exists nowhere
else.

Talk to Vu in Vietnamese, technical terms in English.

## 1. Resolve the work and the repo

- **Main checkout:** the first entry of `git worktree list`
  (`~/git/next-deal-workspace/next-deal`). Run every git command as
  `git -C <main> …`. Never remove it, check anything out in it, or touch its
  uncommitted `.vscode/extensions.json`.
- **Branch:**
  - PR number: `gh pr view <n> --json number,state,mergedAt,headRefName,url,title`.
  - Branch name: use it.
  - Nothing: the current branch (`git branch --show-current`) if the session
    is in a worktree under `.claude/worktrees/`; else ask.
- **Slug:** the branch name after `phase-<n>/`, which is also the worktree
  folder and the notes folder `~/git/next-deal-workspace/qa/work/<slug>/`.

The same steps work for next-deal-ai (pass its path to the scripts).

## 2. Scan (read-only)

```bash
${CLAUDE_SKILL_DIR}/scripts/scan.sh <branch> <main>
```
It runs `git fetch --prune` (GitHub may already have deleted the remote
branch), then prints for every local or remote branch whose name contains the
argument:
- `worktree`, `dirty_files` (with the list), `process` lines (programs whose
  working directory is in the worktree), `notes` (the qa/work folder);
- `remote_branch`, `unpushed_commits`, `in_origin_main_by_ancestry`;
- each `pr` with state (`MERGED`, `CLOSED`, `OPEN`), head sha and merge time,
  and `commits_not_in_pr_<n>` (local commits in neither the PR head nor main;
  it fetches `pull/<n>/head` if needed);
- `stash` entries made on the branch.

Also check ignored files that are not build output, deps or a copied `.env`:
`git -C <wt> status --short --ignored | grep -v -e node_modules -e dist -e '\.nx' -e '\.next' -e out-tsc -e '\.env$'`.
Anything that looks like work (screenshots, notes) is moved to
`qa/work/<slug>/` before removal.

## 3. Gate per branch

A branch and its worktree are **safe** when all hold:
1. A PR from it is `MERGED`.
2. `dirty_files: 0`.
3. `commits_not_in_pr_<merged n>: 0`, and `unpushed_commits` is 0 or the
   remote branch is gone.
4. No `stash` lines.
5. No `process` lines other than this Claude session (see step 5).

Show Vu the list of what will be removed, then remove safe branches without
waiting. For anything unsafe, ask **once**, in one question listing every
unsafe branch and why:
- **PR closed, not merged:** say whether another PR for the same work merged.
- **No PR:** the branch may hold unpublished work.
- **PR still open:** stop; nothing to clean.
- **Uncommitted files, unpushed commits, commits not in the PR, stashes:**
  list them. Offer to push them to a new PR or keep the branch. Never discard
  them silently.

Never delete a branch that is checked out in the main checkout; report it.

## 4. Notes

`qa/work/<slug>/` (research.md, PR notes) and `qa/<feature>/run-*.md` are
outside the repo, so removing the worktree doesn't touch them. Nothing to
move; report where they are.

## 5. Processes

- Lines for **this Claude session** (`claude`, its shell, `caffeinate`) are
  expected when running from inside the worktree. Go ahead, but warn that this
  terminal then sits in a deleted folder.
- Other programs (dev server, test watcher, another agent): stop only the ones
  this session started, by their task or process id. For the rest, skip the
  worktree and say why; never kill them without Vu's OK.

## 6. Remove

**zsh aborts a loop on a glob with no match**: run loops as
`sh <<'EOF' … EOF` or keep globs out of them.

**Mind the working directory.** If this session runs inside the worktree, its
folder disappears and later Bash calls fail. If it entered with EnterWorktree,
leave first with ExitWorktree (`keep`). Otherwise run every command as
`cd <main> && …` with absolute paths, starting with the remove itself.

```bash
cd <main> && git worktree remove <worktree>     # never --force
git -C <main> branch -D <branch>                # squash merges make -d refuse; only after step 3
git -C <main> push origin --delete <branch>     # only if remote_branch: yes and the PR is MERGED
git -C <main> worktree prune
```
- `worktree remove` also deletes ignored files (`node_modules`, the copied
  `.env`). If it refuses (new untracked or modified files), stop and report.
- Verify: `git -C <main> worktree list`, `git -C <main> branch --list '*<slug>*'`,
  `ls <worktree>` (gone).

## 7. Other finished worktrees (one batch)

1. `${CLAUDE_SKILL_DIR}/scripts/sweep.sh <main>` lists local branches whose
   PRs are all merged or closed: `states, branch, worktree or -, PR numbers`.
2. Keep rows with a worktree; run `scan.sh <branch> <main>` for each and apply
   step 3.
3. Ask **once** with AskUserQuestion: "Clean all safe ones (Recommended)"
   (list them) or "Only this one". Name the unsafe ones and their reasons in
   the question; they are never in the batch and need their own run.
4. For each safe one do step 6. Skip any with a foreign `process` line.
5. Branches without a worktree are old refs: offer them in step 8, don't
   delete them in this batch.

## 8. Suggest follow-ups (read-only; do only what Vu picks)

List only the ones that apply, each with the concrete action:
- **tasks.md:** the PR worked a task (`F02 T3` in the title or commits) but
  `git -C <main> grep -n '\*\*T3\*\*' origin/main -- 'specs/features/02-*/tasks.md'`
  shows `- [ ]`. Suggest a small PR ticking it. If it was the last task, check
  the feature's done-updates (`specs/system/*`, `specs/product/pages.md`, the
  `specs/README.md` index, spec status).
- **BrowserStack:** the PR changed `specs/features/*/test-cases.yml`. Check the
  sync run on main (`gh run list --branch main --limit 5`) and re-run
  `node tools/browserstack/src/cli.ts sync-cases --dry-run` on up-to-date main.
- **Manual re-test:** the work fixed a failed case (`F01-TC34`): re-run it with
  `${CLAUDE_SKILL_DIR}/../next-deal-browser-test/` and update the run file.
- **Local test data:** records listed in the notes or a run file's "Data left
  behind", and throwaway databases (`nextdeal_review_<n>`). Local only; Vu
  decides, never delete them yourself.
- **agent-browser:** sessions named after the slug, PR or case
  (`agent-browser session list`; close with `agent-browser --session <name> close`)
  and throwaway profile folders named in the notes. Keep the signed-in
  profile Vu reuses.
- **Servers:** API or web still running from this work (`lsof -i :3000 -i :3001`).
  Stop only those this session started; list the rest.
- **Open questions:** an "Open questions" or "Notes" section in research.md
  or the PR body that is still open: suggest a GitHub issue or a task.
- **Memory:** entries in `~/.claude/projects/*next-deal*/memory/` naming this
  branch, PR or task that are now stale.
- **Old branches without a worktree** from the sweep whose PRs are merged:
  offer `git branch -D` after step 3's gate.
- **Detached worktrees** left by other skills (`review-<n>`, `bisect-<id>` in
  `git worktree list`) with no process inside: offer to remove them.

## 9. Report

Short, in Vietnamese:
- **Removed:** each worktree, local branch and remote branch, including the
  batch.
- **Kept, with the reason.**
- **Notes:** the `qa/work/<slug>/` path.
- **Suggestions:** step 8, numbered so Vu can reply "làm 1, 3".

## Don't

- Use `--force` on a branch worktree, delete `main`, or remove the main
  checkout.
- Delete a branch with commits that are in no PR and on no remote without
  Vu's OK; `push origin --delete` a branch whose PR isn't merged.
- Touch other branches or worktrees outside step 7's approved batch.
- Comment on PRs or issues, close issues, delete local data or browser
  profiles, or stop processes you didn't start.
