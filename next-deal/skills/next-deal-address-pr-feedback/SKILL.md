---
name: next-deal-address-pr-feedback
description: Work through review feedback on a next-deal or next-deal-ai pull request. It fetches the unresolved review threads and PR conversation comments with gh (or takes findings pasted in or produced by /next-deal-pr-review), checks each one against the code, decides fix / fix differently / push back / ask, applies minimal fixes with tests, audits them (all ACs still met, minimal diff, scoped /simplify, /code-review, /security-review), commits with the phase tag and pushes to the PR branch, then drafts a reply per thread. Replies are posted and threads resolved only after Vu agrees. Use when asked to "address PR feedback", "fix review comments on PR 42", "handle the review on my branch", or "/next-deal-address-pr-feedback 42".
argument-hint: "[PR number] (default: the PR for the current branch)"
---

# Address PR Feedback

Review comments are suggestions to evaluate, not orders. A reviewer may lack
context, misread the code, or suggest something that breaks a caller. Check
every comment against the code before changing anything, fix what is right,
push back with evidence on what is wrong, and leave every thread with a reply.

## Ground rules

- **Branch and checkout (Vu's rules, 2026-12-21).** Work in Vu's main
  checkout (`~/git/next-deal-workspace/next-deal`, or `next-deal-ai`),
  switched to the PR's own branch, which is the phase branch:
  `git fetch origin && git switch <branch> && git pull --ff-only`. No git
  worktree, and no new branch for the fixes. Never stage or revert his
  `.vscode/extensions.json`.
- If the checkout has other uncommitted changes when you start, ask before
  switching or touching them; never stash or discard them.
- **Stacked phase PRs.** Each phase PR's base is the previous phase branch
  (the first open one's is `main`). After pushing a fix, merge it forward into
  every later phase branch with a normal merge
  (`[P<m>] Merge phase-<n>/<slug> into phase-<m>/<slug>`), push each, and
  switch back to the PR's branch. Never rebase.
- **Allowed without asking:** fixing, committing with the phase tag, pushing to
  the PR branch. **Never:** force-push, push to main, merge, `--no-verify`.
- **Only after Vu agrees:** posting replies, resolving threads, anything else
  written to GitHub. Draft first, show the exact text.
- Follow next-deal's rules while fixing: `CLAUDE.md`, `specs/constitution.md`,
  `specs/system/ui.md`, `docs/frontend-backend.md`.
- Talk to Vu in Vietnamese, technical terms in English. Never print `.env`
  values; no secrets or emails in commands, commits, replies or chat.

**The three quality bars** (same as `/next-deal-do-task` and
`/next-deal-pr-review`) hold after the feedback round:
1. **100% of the ACs still met.** No fix may break or weaken an AC. Build the
   AC list from the feature in the branch name / commit subjects
   (`specs/features/NN-name/spec.md` and the task in `tasks.md`) before fixing.
2. **Minimal diff.** Each fix is the smallest change that answers the comment.
   A request to refactor code the PR didn't need to touch becomes **Defer**.
3. **Security-reviewed.** `/security-review` and
   `${CLAUDE_SKILL_DIR}/../next-deal-pr-review/references/security-checklist.md`
   on the final diff, with no open exploitable finding.

## Step 1. Collect the feedback

PR number from `$ARGUMENTS`, or `gh pr view --json number,headRefName` in the
checkout.

- **Unresolved review threads** (with ids, path and line):
  ```bash
  gh api graphql -F owner='{owner}' -F repo='{repo}' -F n=<N> -f query='
  query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){
    pullRequest(number:$n){reviewThreads(first:100){nodes{
      id isResolved isOutdated path line
      comments(first:50){nodes{databaseId author{login} body createdAt}}}}}}}' \
    --jq '.data.repository.pullRequest.reviewThreads.nodes[] | select(.isResolved|not)'
  ```
- **Review summaries and conversation comments:** `gh pr view <N> --comments`
  (and `gh api repos/{owner}/{repo}/pulls/<N>/reviews` for review bodies).
- **No PR or local feedback:** findings Vu pasted, or the report of a
  `/next-deal-pr-review` run in this conversation (its Issues, Coding errors and
  Scope tables are the threads).

Skip praise, bot noise (CI, coverage) and threads the author already answered
with no reviewer follow-up. Say what you skipped.

## Step 2. Understand before acting

Read all the feedback before fixing anything; comments are often related. For
each thread:

1. Restate the request in one line. If you can't, it is unclear: mark it
   **Ask** and don't guess.
2. Read the code at the current HEAD (the line may have moved; find it by
   content). Read the whole function and its callers (`rg -n "<name>"`).
3. Check whether a later commit already fixed it (`git log -p` on the file
   since the comment's date).

## Step 3. Decide each comment

| Outcome | When |
|---|---|
| **Fix** | Correct for this codebase, in scope, safe for all callers. |
| **Fix differently** | The problem is real but the suggested code is wrong or worse (breaks a caller, breaks a rule, misses a case). Fix the real problem a better way and explain. |
| **Push back** | Incorrect, conflicts with the spec or a rule, or speculative (YAGNI: `rg` shows nothing would use it). Reply with evidence: code, test, spec AC, constitution rule. |
| **Ask / defer** | Unclear, needs Vu's product decision, or valid but out of scope. Out-of-scope items become a suggested follow-up (a task in `tasks.md` or a GitHub issue), never a silent drop. |

Before accepting a suggestion, check:
- Is it right for THIS codebase, not just good advice in general?
- Does it break existing behaviour or another caller?
- Was there a reason for the current code (comment, commit, `design.md`
  decision)?
- Does it conflict with CLAUDE.md, the constitution or ui.md?
- Does it contradict another reviewer? Flag both to Vu.
- **Does it keep every AC met?** If it changes behaviour an AC defines, it is
  **Push back** (quote the AC) or **Ask**, unless Vu agrees to change the spec;
  then the spec changes in the same commit (C12).
- **Does it keep the diff minimal?** Widening the PR (refactor of untouched
  code, a new abstraction) is **Defer**. A smaller way to fix the real problem
  is **Fix differently**. Reusing an existing helper or removing unneeded code
  shrinks the diff: accept it.
- **Is it safe?** A suggestion that opens a security issue (org scoping, open
  redirect, secret in `NEXT_PUBLIC_*`, PII in logs, UI-only authorisation) is
  **Fix differently** or **Push back** with source → sink → impact. A security
  comment from the reviewer gets top priority and is verified, not dismissed.

Be honest both ways: don't agree just to close a thread, and don't defend code
that is wrong.

## Step 4. Show the plan, then fix

Show Vu the plan (in Vietnamese):

```markdown
| # | Thread (file:line, reviewer) | Request (1 line) | Outcome | Plan / reason |
```

Blocking and correctness first; group items that touch the same code. Wait for
Vu to confirm or adjust the plan before editing (he may overrule a push-back or
answer an **Ask** item).

Fix **one item at a time**:
1. The minimal change that answers the comment. No unrelated refactors,
   renames, reformatting or new helpers unless the comment asks for exactly
   that.
2. A test that would fail without the fix when the item changes behaviour,
   named after the AC it proves (`it('AUTH-R19.5 ...')`).
3. Follow-ups the change needs: `pnpm api:generate` after a controller or DTO
   change (commit the generated files); `pnpm db:generate` +
   `pnpm db:migrate --name <change>` after a schema change; message keys in
   `apps/web/messages/en.json`; the spec when behaviour changes.
4. Quick loop: `cd apps/web && pnpm exec vitest run specs/<file>.spec.tsx` (or
   the project's own spec file) for red/green.

## Step 5. Audit the fixes

The feedback diff is `git diff` (uncommitted) or `git diff <last-pushed-sha>`.
The full PR diff is `git diff origin/main...HEAD` plus the working tree.

1. **AC re-check (bar 1).** For each AC, the code (`file:line`) and its test
   still hold. `grep -rn "<AC id>" apps libs infra` lists the proofs.
2. **Minimal-diff pass (bar 2).** Tag every hunk of the feedback diff with the
   thread it answers or the test or generated update it needs. Revert untagged
   hunks.
3. **`/simplify`** (Skill tool), scoped to the feedback diff. Accept a cleanup
   only if it keeps behaviour, touches only lines this round changed, and
   doesn't grow the diff.
4. **`/code-review high`** (Skill tool; never `max`/`ultra`). Fixes add their
   own bugs. Verify each finding against the code; fix only real ones.
5. **`/security-review`** (Skill tool) plus the security checklist sections the
   full PR diff touches. If it only reads committed changes, apply the
   checklist to the uncommitted diff yourself. Fix any exploitable finding.
6. **Checks, through Nx:**
   `pnpm nx run-many -t lint typecheck test -p <projects>`, plus `int-test`
   when API or tenancy code changed, and
   `pnpm exec prettier --check <changed files>`. A timeout under parallel load:
   re-run that file alone before calling it a failure. If steps 1–5 changed
   code, run the checks again.

Record: ACs n/n, hunks reverted, review findings fixed or dismissed, security
result, check results.

## Step 6. Commit and push

1. If an AC is not met or a security finding is open, stop and tell Vu first;
   don't push.
2. Commit with the phase tag (current phase from `docs/phases.md`, or the
   phase of the PR's other commits):
   `[P2] F01 T31: Address review: <what changed>` (or `[P2] F01: ...` when not
   tied to a task; `[AI-P<n>]` in next-deal-ai). Stage files by name. End the
   message with the `Co-Authored-By` trailer from the harness. Never
   `--no-verify`; if a hook fails, fix the cause.
3. `git push origin HEAD:<branch>`. If the push is rejected because the remote
   moved, `git pull --no-rebase origin <branch>`, re-run the checks, push
   again. Never rebase or force-push. Then merge forward into the later phase
   branches (Ground rules) and check their CI too.
4. `gh pr checks <N> --watch`. A red check from your change: fix it the same
   way.

## Step 7. Draft replies and wrap up

One reply per thread, short and factual, in English (GitHub). Comment on the
code, not the person; no flattery, no over-apologising.

- **Fixed:** "Fixed in `<short-sha>`: <what changed, one line>. Added a test for <case>."
- **Fixed differently:** "Addressed the underlying issue by <change> instead, because <reason, e.g. `useFoo` is also called from `bar.tsx:40` with ...>."
- **Push back:** "I'd keep this as is: <evidence: code ref / test / AC / rule>. Happy to change if <condition>."
- **Ask:** "<specific question>. Depending on the answer I'd <option A> or <option B>."
- **Deferred:** "Valid, but outside this PR's scope. Suggested follow-up: <one-line title>."

Then report to Vu (Vietnamese, short): `git diff --stat` of the round, counts
of fixed / fixed differently / pushed back / asked / deferred, the commit sha,
CI state, and the audit line:
`ACs <n>/<n> ✅ · minimal-diff: <k> hunks reverted · code-review: <x> fixed ·
security: <no findings | n fixed>`.

Offer to post the replies (only after Vu agrees, showing the exact text):
- Reply in a review thread:
  `gh api -X POST repos/{owner}/{repo}/pulls/<N>/comments/<comment databaseId>/replies -f body="<reply>"`
- Reply to a conversation comment: `gh pr comment <N> --body-file <file>`
- Resolve a thread (only Fixed items, only if Vu wants it):
  `gh api graphql -f id=<thread id> -f query='mutation($id:ID!){resolveReviewThread(input:{threadId:$id}){thread{isResolved}}}'`

Stop only processes you started. Leave the checkout on the PR's branch so Vu
can review it there.
