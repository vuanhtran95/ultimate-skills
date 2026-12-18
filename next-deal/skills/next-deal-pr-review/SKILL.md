---
name: next-deal-pr-review
description: Deep, read-only review of a next-deal or next-deal-ai pull request (GitHub PR number, branch name, or the current branch vs main) in four phases. First it explains the task and the expected behaviour from the spec (ACs by id, tasks.md, design.md), then it reviews the business logic (traces callers and data flow, requires 100% of the ACs the PR claims to map to code and a test named after the AC, checks org isolation, auth and security with a stack-specific checklist and /security-review), then the coding standards (CLAUDE.md, constitution, ui.md, frontend-backend.md, a minimal-diff check and an independent /code-review pass), then it verifies the ACs and suspected bugs in the real local app with agent-browser (PR build vs main). Reports only proven issues, in Vietnamese, with concrete fixes. Use when asked to "review PR 42", "review this PR", "deep review", "check the business logic of my branch", or "/next-deal-pr-review 42".
argument-hint: "[PR number | branch | base..head] [--repo next-deal|next-deal-ai] [--base <branch>] [--no-browser]"
---

# Deep PR Review

A diff only shows what changed. Bugs live in how the change meets code that
did not change: callers, guards, the generated client, server actions, cookies,
org scoping. This skill works in four phases, always in this order:

1. **Task & expectation**: what the PR is meant to do, from the spec.
2. **Business logic** (most of the effort): does the code do exactly that, for
   every case, without breaking what works? Includes the **security pass**.
3. **Coding standards**: does it follow next-deal's rules, and is it the
   **minimal** change that meets the ACs?
4. **Browser verification**: run the PR build locally, check the ACs and the
   suspected bugs from Phase 2, compare with `main`.

Never reorder or merge the phases. Phase 4 comes last so it can target what
code reading found.

**Reporting bar: only very-high-confidence issues and real coding errors.** A
finding goes in the report only if it is proven by the code (a quoted line plus
a concrete failure scenario), by a unit test, or in the browser. Coding errors
are things that are actually wrong: a broken condition, a type hole, a crash
path, or a broken constitution rule (`specs/constitution.md` C1–C18). Leave out
suspicions, nits, style, questions, strengths and test advice not tied to a
proven bug. If something can't be proven, try harder or drop it. One exception:
a one-line note when the PR and its spec don't match (wrong feature id, task
already ticked elsewhere), because that changes how the review reads.

**The three quality bars.** The verdict can be ✅ Ready only when all hold:
1. **100% AC coverage:** every AC the PR claims is met in code (`file:line`)
   and proved by a test whose name starts with the AC id (or a `(manual)` item
   in the feature's Verify list, `specs/system/quality.md` Traceability). A
   partly met AC counts as not met.
2. **Minimal diff:** every hunk serves an AC, the root cause, a test, or a
   required spec/generated-file update. Anything else is reported with proof.
3. **Security-reviewed:** the security pass found no exploitable issue.

**Read-only.** Never switch branches, stash, edit or commit in Vu's checkout.
Use `git show`, `git diff` and a temporary detached worktree. Never write to
GitHub (no comments, reviews, labels) unless Vu asks.

**Talking to Vu:** the report and questions are in Vietnamese, technical terms
in English. No secrets, tokens or emails in commands, files or chat; never
print `.env` values.

## Step 0. Resolve the target

Workspace: `~/git/next-deal-workspace`. Pick the repo from `--repo`, the PR URL,
or the current directory (`next-deal` or `next-deal-ai`). Run
`git fetch origin main` first.

| Input | How to get the diff |
|---|---|
| empty | current branch vs main: `git diff $(git merge-base origin/main HEAD)...HEAD` |
| a number | `gh pr view <N> --json title,body,headRefName,headRefOid,baseRefName,commits,files`, `gh pr diff <N>`, then `git fetch origin pull/<N>/head` |
| branch or `base..head` | `git fetch origin <branch>`, then `git diff origin/main...origin/<branch>` |

If the head is not checked out, add a read-only worktree:
`git worktree add --detach .claude/worktrees/review-<N> <head-sha>` (under the
repo, so Vu's checkout stays untouched). Remove it at the end
(`git worktree remove --force <path>`).

Size the diff with `git diff --stat`. Ignore `pnpm-lock.yaml`,
`libs/api-client/openapi.json`, `libs/api-client/src/generated/**` and
`libs/data/src/generated/**` when sizing (check them only for drift, Part B).
Over ~40 files or ~1500 lines: review in passes by layer (data → api → client
→ web → tests) and say so.

## Phase 1. Task & expectation

Write down what the change should do, in plain words, before judging code.

1. **Collect intent**, in this order:
   - The feature and task from the branch (`phase-2/f01-form-errors`), the PR
     title and commit subjects (`[P2] F01 T3: ...`; `[AI-P<n>]` in
     next-deal-ai).
   - The feature folder `specs/features/NN-name/`: `spec.md` (status, ACs by
     id like `AUTH-R19.5`), `tasks.md` (the task, its ACs, the Verify list),
     `design.md` (decisions, endpoints, DTOs), `test-cases.yml`.
   - For a bug from a manual run (`F01-TC34`): the run file in
     `~/git/next-deal-workspace/qa/<feature>/`. For a GitHub issue:
     `gh issue view <n>`.
   - The PR body (Why / What changed / Tests) and `git log base..head`.
   - If none of these exist, infer from the code and say the intent is inferred.
2. **Understand the domain.** `specs/glossary.md`, the `specs/system/*` files
   the design links to, and the base behaviour of the touched page or endpoint
   (`git show origin/main:<path>`), so you can explain before → after.
3. **Write the expectation** (report section 1):
   - **Problem:** what is wrong or missing today.
   - **Expected behaviour:** the AC ids the PR claims, quoted short. Derived
     ones are marked `(derived)`.
   - **Unspecified:** what the spec doesn't say but the code had to decide
     (empty states, non-member access, error copy).
   - **Spec check:** does the PR change the spec when it changes behaviour
     (C12)? Is the task box ticked in the same PR? Was the spec `draft`?
4. If the expectation is still unclear, list the open questions. Don't invent
   requirements.

## Phase 2. Business logic (deep)

1. **Read beyond the diff.** For every non-trivial changed file, read the whole
   file at the head. For every changed export (function, hook, server action,
   DTO, guard, service method, component prop), find its callers
   (`rg -n "<name>"`) and read the call sites the change could break. Compare
   with `git show <base>:<path>` to see what was removed.
2. **Trace the data flow** for each behaviour change. next-deal's path is:
   page or server action → `@/lib/api/server` function (or client hook →
   `/backend/[...path]` route handler) → `Authorization` + `x-org-id` headers →
   `AuthGuard` / `ActiveOrgGuard` / `ValidationPipe` → controller → service →
   ZenStack client → Postgres → response DTO → generated client → UI
   (`revalidatePath`, redirect, toast, `FormAlert`). Mismatches between layers
   are where bugs are (`docs/frontend-backend.md` §1).
3. **Map ACs to code and tests (bar 1).** For each AC id:
   `grep -rn "<AC id>" apps libs infra` finds its tests. Point to the
   implementing `file:line` and the test, then decide met / partly / not met.
   Partly or not met is Blocking. Met in code but no test that would fail
   without it is 🟠 Should fix (name the missing test).
4. **Work through `${CLAUDE_SKILL_DIR}/references/checklist.md` Part A**
   (fit, business rules, tenancy and auth, data and API behaviour, React and
   Next.js correctness, error states, tests). Skip sections the diff doesn't
   touch.
5. **Run the tests** the PR touches, through Nx in the review worktree:
   `pnpm nx run-many -t test -p <projects>`, plus `int-test` when API code or
   tenancy changed (needs local Postgres). A timeout under load (e.g.
   `lint-rules.spec.ts`): re-run that file alone before calling it a failure.
6. **Security pass (bar 3).** Always, even for "UI only" diffs.
   - Go through `${CLAUDE_SKILL_DIR}/references/security-checklist.md` for
     every section the diff touches, including `package.json`,
     `pnpm-lock.yaml`, `.env.example` and the web build target's env inputs.
   - Then an independent pass:
     - **Current checked-out branch:** run `/security-review` (Skill tool).
     - **Any other PR or branch:** `/security-review` only reads the checked
       out branch, and this review must not switch. Spawn a read-only
       general-purpose subagent with its working directory set to the review
       worktree. Give it the diff command (`git diff <base>...<head-sha>`), the
       checklist path, and: "Security review in the style of /security-review:
       only issues with a concrete source → sink → impact chain and confidence
       ≥ 8/10. Exclude DoS, rate limiting, missing hardening headers and
       test-only code. Return ≤ 20 lines with `file:line`."
   - Every candidate goes through the verify filter. A proven exploitable issue
     is Blocking.

## Phase 3. Coding standards

1. Read `CLAUDE.md`, `specs/constitution.md`, and for the touched areas
   `specs/system/ui.md` (web UI), `docs/frontend-backend.md` (endpoints,
   client, forms), `specs/system/quality.md` (tests, logging),
   `specs/system/auth-and-tenancy.md` (auth, org). In next-deal-ai, its own
   `CLAUDE.md` and `specs/contract.md`.
2. **Work through `${CLAUDE_SKILL_DIR}/references/checklist.md` Part B.**
3. **Minimal diff & simplicity (bar 2)**, the `/simplify` lens, reported only.
   Work through checklist §13. Tag every hunk with the AC, root cause, test or
   required update it serves. Report untagged hunks, duplicates of an existing
   helper (cite its `file:line`), abstractions used once, unused surface
   (`rg` shows 0 callers), dead or debug code. The fix is always smaller.
4. **Independent bug pass:** `/code-review high <branch>` (Skill tool; never
   `max`/`ultra`; no target for the checked-out branch). Its output is
   candidates only; each goes through the verify filter; merge duplicates.
5. Only flag what lint, Prettier and typecheck don't catch. A broken
   constitution rule is Blocking; other standards issues are Should fix.

## Phase 4. Browser verification (agent-browser)

Show in the real local app that the ACs hold on the PR build, and confirm or
drop each suspected runtime bug. The mechanics (Postgres, build and start,
sign-in, Cognito stubs, measuring) are in
`${CLAUDE_SKILL_DIR}/../next-deal-browser-test/SKILL.md`; follow it. The
differences: you run the **PR head in the review worktree**, and you **post
nothing**.

**When:** whenever the diff changes something a user can see or do (pages,
components, forms, server actions, endpoints behind a page). A unit test is not
a reason to skip. Skip only when Vu passed `--no-browser`, the change is
tests/docs/tooling/infra only, or the flow can't be reached locally (say why in
one line). next-deal-ai PRs: usually skip unless the PR changes something the
web app shows.

1. **Plan the cases** (in the scratchpad): one per AC (reuse the feature's
   `test-cases.yml` steps where they fit), one per Phase 2 finding with a
   visible effect (say what would prove it, e.g. count requests with
   `agent-browser network requests --filter /backend/`), and one regression
   case for the main existing flow the change could break.
2. **Build and start the PR head** in the review worktree:
   - `pnpm install --frozen-lockfile --prefer-offline` (in the background).
   - Copy `.env` from Vu's checkout if missing (never print it).
   - Database: `pnpm deps:up`. If the PR adds a migration, point the
     worktree's `DATABASE_URL` at a throwaway database
     (`nextdeal_review_<N>`) so Vu's dev database keeps main's schema; then
     `pnpm db:deploy` and `pnpm db:seed` there. Drop it at clean-up.
   - Ports 3000 (web) and 3001 (API): check with `lsof -i :3000 -i :3001`. If
     Vu's own servers hold them, never stop them: ask Vu or skip Phase 4.
   - Build and start API and web as the browser-test skill says, with
     `run_in_background`; wait until both answer.
3. **Sign in:** never ask for or type Vu's password. Reuse the signed-in
   profile from the browser-test skill, or open a headed window and ask Vu to
   sign in and reply "xong". Flows that would change a real Cognito account
   (sign up, confirm, reset or change password) are stubbed in the page as the
   browser-test skill describes; check `network requests` that no real Cognito
   call went out.
4. **Run each case:** `agent-browser snapshot -i` → act → re-snapshot. Radix
   menus and selects need `click @eN` / `hover @eN`, not `element.click()` in
   `eval`. **Measure, don't eyeball** (`getBoundingClientRect`,
   `getComputedStyle`, network requests, console errors). For layout cases
   check widths 360 / 768 / 1280. Screenshot each view to
   `~/git/next-deal-workspace/qa/<feature>/review-<N>/after-<case>.png` and
   read the image to confirm it shows the right thing. Test data goes in the
   local database only; list what you created. Seed cross-org data with SQL
   when the UI can't (for org-isolation cases).
5. **Before (main), only where it adds information** (reproduce the original
   bug, or a visual change): stop your servers,
   `git -C <worktree> checkout --detach origin/main`, rebuild, restart, capture
   `before-<case>.png`.
6. **Feed results back:**
   - AC holds → ✅ in **What was checked**, with the evidence path.
   - AC fails in the browser → Blocking, with steps, measurement, screenshot.
   - Suspected bug reproduced → confidence `high (reproduced in browser)`. Not
     reproduced after a fair try → keep only if the code proof stands alone.
   - New problem seen only in the browser (console error, layout break, wrong
     request) → a candidate for the verify filter.
7. **Clean up:** `agent-browser close`, stop only the servers you started (by
   PID; check with `ps`), drop the throwaway database, remove the worktree.
   Evidence stays local in `qa/` unless Vu asks to put it in the PR.

## Verify every candidate finding

1. **Re-read the code** that proves it. Quote the exact lines.
2. **Concrete failure scenario** (logic): input/state → what happens → what the
   user or system sees. If you can't write one, drop it. Standards findings
   cite the exact rule (CLAUDE.md line, constitution C-number, ui.md rule).
3. **Not already handled** elsewhere (a guard, a DTO validator, a default, a
   test that pins the behaviour).
4. **In scope:** introduced or made worse by this PR. Serious pre-existing
   problems go in a short separate list.
5. **High confidence:** reproduced in the browser, in a throwaway unit test (in
   the review worktree, deleted afterwards), or proven line by line.

Do NOT report: what lint/Prettier/typecheck enforce, preferences, speculative
needs (YAGNI), code you didn't read, generic advice without a specific case.

## Report

Tables first, in Vietnamese (technical terms in English). One fact per cell, at
most ~15 words, paths in backticks. Status icons: ✅ pass · ❌ fail · ⚠️ not
verified or partial · ⏭️ skipped · 🔁 same as main. At most ~10 rows per table;
merge similar rows. An empty table keeps its header plus `| — | Không có. | | |`.

````markdown
## Review: <title> (PR #<N>, <repo>)

| | |
|---|---|
| **Verdict** | ✅ Ready · ⚠️ With fixes · ❌ Not ready (one sentence) |
| **Task** | F01 T31 – <task title> (note if PR and spec don't match) |
| **PR does** | <one line> |
| **Size** | <N> files · +<a> / −<b> (generated files excluded) |
| **Tests** | ✅ <command>: <n> pass · ✅ int-test: <n> pass |
| **Browser** | ✅ Done on `<sha>` · ⏭️ Skipped: <reason> |
| **ACs** | ✅ <n>/<n> met with tests · ❌ <k> not met · ⚠️ <j> untested |
| **Spec** | ✅ updated with the behaviour · ❌ behaviour change without spec change |
| **Minimal diff** | ✅ every hunk needed · ⚠️ <n> hunks no AC needs |
| **Security** | ✅ No exploitable issue (checklist + /security-review) · ❌ <n> found |
| **Issues** | <n> blocking · <n> should fix · <n> coding errors · <n> scope |

### What was checked
| # | Check | Code | Result | Proven by |
|---|---|---|---|---|
| AUTH-R19.5 | <AC, short> | `file.tsx:174` | ✅ Met | code + `it('AUTH-R19.5 …')` + browser |
| R1 | Regression: <caller / flow> | `caller.tsx:66` | ✅ Safe | code |
| T1 | Tenancy: other org can't read <model> | `x.service.ts:40` | ✅ Safe | int-test |
| S1 | Security: <area> | `file.ts:88` | ✅ Safe | code + /security-review |

### Issues
| # | Severity | Where | Problem | Proven by |
|---|---|---|---|---|
| 1 | 🔴 Blocking | `path/file.ts:42` | <short claim> | browser |

Then for each issue:

**#1 <short claim>**
- **Scenario:** <input/state> → <what happens> → <what the user sees>
- **Fix:**
```diff
- current code
+ suggested code
```

### Coding errors
| Where | What's wrong | Rule | Fix |
|---|---|---|---|

### Scope & simplicity
| Where | Not needed because | Proof | Smaller fix |
|---|---|---|---|

### Browser check
PR head `<sha>` on `localhost:3000` vs main · data: <what was seeded>

| Case | Result | Key observation (measured) | Screenshot |
|---|---|---|---|
````

No Questions, Nits or Strengths sections. A missing or failing AC is both a ❌
row in **What was checked** and an Issue.

- **Blocking** = wrong behaviour, an unmet or partly met AC, a cross-org read or
  write, an auth bypass, data loss, an exploitable security issue, a crash, a
  broken contract with callers or with next-deal-ai, a broken constitution rule.
  **Should fix** = a proven bug with smaller impact, or an AC without a test.
  **Scope** items are never Blocking, but the verdict can't be ✅ while any is
  open.
- **Verdict:** ✅ only when all three bars hold and nothing is Blocking. ⚠️ for
  Should fix / Scope only. ❌ for any Blocking.
- Every finding has `file:line`, proof and a concrete fix (`diff` under ~15
  lines). Comment on the code, not the author. Order by severity.

## Offer next steps

After the report, offer (don't do without being asked):
- fixing the findings with `/next-deal-address-pr-feedback` (it takes this
  report as input);
- posting the findings on the PR with `gh pr review <N> --comment --body-file`
  or line comments through `gh api`. Show the exact text first and post only
  after Vu agrees. Screenshots go in only if Vu picks them, after checking
  them for personal data.

Clean up any worktree, database, server and browser session you started.
