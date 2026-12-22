---
name: next-deal-do-task
description: Autonomous task-to-PR for next-deal. Give it a feature task (F02 T3, or F02 for its first unticked task), a bug from a manual test run (F01-TC34) or a GitHub issue number, and it runs without asking questions. It reads the spec, task, run file or issue, works in Vu's main checkout on the phase's branch (phase-<n>/<phase-slug>; no worktrees, no task branches), investigates with /next-deal-investigate, writes a plain-English brief and an AC matrix keyed by the spec's AC ids, implements the smallest change that covers every AC with code and a test named after it, updates specs and docs in the same PR, audits with a minimal-diff pass, /simplify, /code-review, /security-review and a fresh-context reviewer, verifies through Nx, then pushes to the phase branch and opens or updates the phase's PR (draft when a quality bar is not met; work outside any phase goes straight to main) and watches CI. It stops early only for a hard blocker or a draft spec. Use when asked to "do F02 T3", "do the next F02 task", "fix F01-TC34", "take issue 12 to a PR", or "/next-deal-do-task F02".
argument-hint: "<F02 T3 | F02 | F01-TC34 | issue-number>"
---

# Do task: autonomous, task → PR

Vu gives a task id and gets back an **open GitHub PR** that is implemented,
tested and audited. **Do not ask Vu questions during the run**, with one
exception: the draft-spec rule in Step 1. Make every other decision yourself
with the defaults below, write each decision and assumption down, and put them
in the PR body and the final report.

Running this skill authorises: switching Vu's main checkout to the phase
branch (creating it from `origin/main` only when the phase starts),
committing, pushing that branch, and opening or updating the phase's one PR;
for work that belongs to no open phase, committing and pushing to `main`
without a PR. It does **not** authorise merging, force-pushing, rebasing a
pushed branch, creating any other branch or a git worktree, commenting on or
closing issues, creating paid AWS resources, or deleting anything.

**Vu's rules (2026-12-21), which win over anything older in this skill:**
- One checkout: `~/git/next-deal-workspace/next-deal`, switched to the branch
  being worked on, so Vu can open it there. No `git worktree`.
- Branches: only `main` and one branch per phase (`phase-<n>/<phase-slug>`,
  next-deal-ai `ai-phase-<n>/<phase-slug>`). Every task, fix, review fix and
  test-case batch of the phase goes on that branch, in its one PR, merged once
  by Vu. Never a branch per task.
- Fixes outside a phase (tooling, config, a flaky test, a doc on a finished
  phase): commit on `main` and push to `main`, no PR.

```
0 Setup → 1 Inputs → 2 Branch + investigate → 3 Decide + brief + AC matrix
+ docs decision + plan → 4 Implement (TDD, minimal) + specs/docs → 5 Verify + local commit
→ 6 Audit (AC gate → minimal diff → /simplify → /code-review → /security-review
  → fresh reviewer) → 7 Push, PR, CI → Report
```

## The three quality bars

Every PR this skill opens meets all three. If one isn't met, the PR is a draft.

1. **Every AC covered.** Every acceptance criterion the task covers (the spec
   ids like `AUTH-R19.5`) is in `acs.md` with the code that implements it
   (`file:line`) and a test named after it (`it('AUTH-R19.5 ...')`) that would
   fail without it. A `(manual)` AC needs a test case in `test-cases.yml`
   instead. "Partly met" counts as not met. The task is ticked in `tasks.md`
   in the same commit as its code.
2. **Minimal diff.** The smallest change that meets bar 1. Every hunk is there
   because an AC, the root cause, a test or a planned spec/doc update needs it.
   No drive-by refactors, renames, reformatting, extra abstractions, "while I'm
   here" fixes, speculative options or unused exports. Reuse an existing helper
   or component instead of writing a new one. Docs from the Step 3 docs
   decision are allowed hunks (tagged `D<n>`); unplanned docs are not.
3. **Security-reviewed.** `/security-review` and
   `${CLAUDE_SKILL_DIR}/../next-deal-pr-review/references/security-checklist.md`
   ran on the final diff, with no open exploitable finding.

## Principles

- **Read in parallel, write in one thread.** Subagents may search, read,
  summarise and review; they never edit. All edits happen in the main session,
  and a change stays with its tests.
- **Decide, don't ask.** When something is ambiguous, pick what the spec,
  `design.md` and existing code point to, the option safest for users, and
  write it under "Assumptions".
- **The spec is part of the change.** If the spec is wrong or silent, change it
  in the same PR. A behaviour change without a spec change is incomplete.
- **Evidence, not "looks done".** Every gate needs real command output.
- **Keep context lean.** Push bulky reading (old PRs, test logs, long specs)
  into subagents that return short summaries. Keep working notes in the
  scratch folder.
- **Draft when unsure.** If a bar isn't fully met, still deliver, as a **draft
  PR** with a "⚠️ Needs attention" section at the top.

## Hard blockers: the only reasons to stop without a PR

Stop and report (in Vietnamese, saying what is needed to continue) only when:
1. **No input found:** the task, test case or issue doesn't exist.
2. **The feature's status is `draft`** and Vu didn't explicitly ask to build it
   anyway. List the spec's open questions, each with the option you recommend,
   and stop (Step 1).
3. **The fix belongs in next-deal-ai or needs a contract change**
   (`next-deal-ai/specs/contract.md`). A change across the line starts with a
   contract PR there. Report the proven cause and what the contract change
   would be.
4. **`gh` is not authenticated or the push is rejected.** The work stays
   committed on the branch; give Vu the exact command to run.

Everything else, such as vague requirements, failing gates or risky files, is
handled by deciding and documenting, or by a draft PR.

## Step 0. Setup and resume

1. Parse `$ARGUMENTS` into a work id and kind:

   | Input | Kind | Work id |
   |---|---|---|
   | `F02 T3` | task | `f02-t3` |
   | `F02` | task: the first unticked `T<n>` in its `tasks.md` | `f02-t<n>` |
   | `F01-TC34` | bug from a manual run | `f01-tc34` |
   | `12` or `#12` | GitHub issue | `gh-12` |

2. Scratch folder (outside the repos, never committed):
   `~/git/next-deal-workspace/qa/work/<work-id>-<slug>/` (`<slug>` is 2–5
   lowercase kebab-case words). Resume if it exists: read `status.md` and the
   files it lists, switch the checkout to its branch, and continue from the first phase not
   done.
3. Preflight: `gh auth status` (note it for blocker 4; it matters only at
   Step 7). `git -C ~/git/next-deal-workspace/next-deal fetch origin main`.
4. Keep `status.md` updated after every phase: phase checklist,
   branch, decisions so far, next step.

## Step 1. Inputs

Repo root below is `~/git/next-deal-workspace/next-deal` (read from
the phase branch on `origin`, or `origin/main`, which may be ahead of the
checkout).

- **Task:** read `specs/constitution.md`, then the feature's `spec.md`,
  `design.md` and `tasks.md` in `specs/features/NN-name/`, and the
  `specs/system/*` files the design links to. From the task line take the
  `_Serves:_` ids (`TEN-R5` means every `TEN-R5.<m>`; `(UI)` means only the UI
  parts) and the `_Done when:_` line. Note `tasks.md` § Verify rows that
  mention those ids.
- **Bug from a run:** find the case in the newest
  `~/git/next-deal-workspace/qa/<feature>/run-*.md` that has it (table row and
  the "Found" section), and the case in the feature's `test-cases.yml`
  (`covers`, `steps`, `expected`). Then read the spec sections for the covered
  ACs.
- **GitHub issue:** `gh issue view <n> --repo vuanhtran95/next-deal --comments`.
  Map it to the feature and ACs it touches by grepping `specs/` for the
  behaviour.
- **Draft rule** (from CLAUDE.md): read the feature's `status` front matter.
  If it is `draft` and Vu didn't explicitly ask to build anyway, stop (blocker
  2). If he did, set `ready` in `spec.md` front matter and in the
  `specs/README.md` index, add a change-log row ("Vu asked to build anyway"),
  and go on. When this is the feature's first task, `ready` becomes
  `in-progress` the same way.
- **Phase tag:** the feature's phase in `docs/phases.md` (F07–F21 and F25 are
  Phase 7). Work not tied to a feature uses the current phase: the first row
  not marked Done.
- Size it: **Small** (one clear change, low risk) or **Standard** (everything
  else). Small skips the side-research subagents.

## Step 2. Branch and investigate

1. Pick the branch and switch the main checkout to it:
   - The work belongs to a phase whose PR is open (or that is starting now):
     that phase's branch. Find it with `git branch -r --list 'origin/phase-<n>/*'`
     and `gh pr list --head <branch>`. Create it only when the phase starts:
     `git switch -c phase-<n>/<phase-slug> origin/main`, slug from the phase
     theme in `docs/phases.md` (e.g. `phase-4/file-uploads`).
   - The work belongs to no open phase (a phase already merged, tooling, a
     flaky test): `main`.
   ```bash
   cd ~/git/next-deal-workspace/next-deal
   git status --porcelain     # must be empty, except Vu's .vscode/extensions.json
   git fetch origin && git switch <branch> && git pull --ff-only
   pnpm install --frozen-lockfile
   ```
   If the tree has other uncommitted changes, stop: they are Vu's or an
   earlier run's (blocker; say which files). Never stage or revert
   `.vscode/extensions.json`. Phase branches are stacked (each PR's base is
   the previous phase branch, the first one's is `main`): a fix to an earlier
   phase is committed on that phase's branch and merged forward branch by
   branch with normal merges (`[P<n>] Merge phase-<m>/<slug> into ...`).
2. Run `/next-deal-investigate <work-id> autonomous` (Skill tool). Hand over
   what Step 1 read so nothing is fetched twice, and say the branch
   is already checked out. In autonomous mode it records assumptions instead of
   asking. For a bug it proves the root cause; for a task it maps the code to
   change and the existing pattern to copy.
3. For Standard work, start these **read-only subagents in parallel**, each
   returning ≤ 30 lines with `file:line` refs and links:
   - **Spec cross-references:** where else the AC ids and the touched
     behaviour appear (`grep -r` over `specs/`, `docs/`, code and tests), and
     which `design.md` decisions (`<CODE>-D<n>`) constrain the change.
   - **Prior PRs and history:** `gh pr list --state all --search "<words>"`,
     `gh issue list --search`, `git log -S/--grep` on the touched code, and
     what each change intended.
4. **Root-cause escalation:** if 3+ plausible causes remain and none can be
   proven quickly, run one subagent per hypothesis, each trying to prove *or*
   refute it, then continue with the survivor.
5. Write `research.md` (facts, evidence, blast radius, assumptions).
   **Self-gate:** the root cause must explain every symptom in the run file or
   issue. If it stays "probable" after real effort, continue with the most
   likely cause and make the PR a draft.

## Step 3. Decide, brief and plan

1. **Choose the approach**, in priority order:
   1. Correct for every AC and every caller in the blast radius.
   2. Smallest safe change: fix the cause, not the symptom.
   3. Follows `constitution.md`, the feature's `design.md`, `specs/system/*`
      (UI rules in `ui.md`) and every CLAUDE.md convention.
   4. Stays inside what the spec and design already decided. If the change
      needs a new decision Vu hasn't made (a different data model, a new paid
      AWS resource, a change to auth or token handling beyond the task), make
      it, record it as a `design.md` decision, and make the PR a **draft** with
      the reason.
   Record the rejected alternative in one line.
2. **Write `brief.md`**, the plain-English explanation reused in the PR and
   the report:
   ```markdown
   **The problem:** <1–3 sentences: what the user sees going wrong, or what is
   missing, in product terms: pages, buttons, records, roles.>
   **Why it happens:** <1–3 sentences: the cause, so a newcomer understands it.
   For a task: why it doesn't work this way today.>
   **The solution:** <1–3 sentences: what changes and what the user sees
   afterwards; what deliberately stays the same.>
   ```
   Under ~150 words, everyday words, no file paths. Say "probably" if the
   cause isn't proven.
3. **Write `acs.md`**, the AC matrix. It drives bar 1:
   ```markdown
   | AC | Criterion (verbatim from spec.md) | Code (file:line) | Test (file › name) | Status |
   |----|----|----|----|----|
   | AUTH-R19.5 | When ..., the web app shall ... | _tbd_ | _tbd_ | ⏳ |
   ```
   One row per AC id the task serves, text copied from `spec.md`. Add the
   task's "Done when" line as its own row. For a bug, the first row is the
   symptom (`F01-TC34: <expected result from test-cases.yml>`), then each AC
   in the case's `covers`. If the spec has no AC for the behaviour, add one to
   `spec.md` (next free id, never reuse) and mark the row `(new)`. Add
   implicit rows only when the change affects them: each role that can reach
   the page, empty/error/loading states, other orgs' data.
4. **Docs decision.** Read `${CLAUDE_SKILL_DIR}/references/docs-decision.md`
   and decide what this change must update: `spec.md`/`design.md`/`tasks.md`,
   `specs/system/*`, `specs/glossary.md`, `docs/*.md`, CLAUDE.md, README.md,
   `test-cases.yml`, or a why-comment. Write rows in `plan.md` as
   `D1 <doc> → <path> → <trigger it meets>`, or `Docs: none (<reason>)`.
   Always: tick the task in `tasks.md`; update any doc this change makes wrong.
5. **Write `plan.md`** (≤ ~200 lines; ≤ 60 for Small): approach, the **file
   budget** (each file you expect to change and why, including generated
   files and `D<n>` docs), a test plan (a failing test first for bugs), manual
   checks (roles, orgs, empty/populated, widths 360/768/1280 for layout), and
   risks.

## Step 4. Implement (main session only, TDD)

1. **Bugs:** write the failing test first, named after the AC it proves, run
   it, and keep the red output. **Tasks:** write a test per AC alongside the
   code.
2. Implement from `plan.md`, ticking items off and filling `acs.md` as you go.
   Follow the conventions in CLAUDE.md, mainly:
   - `apps/web` never imports `@next-deal/data`; it calls the API only through
     `@next-deal/api-client` (server code: `@/lib/api/server`; client code:
     the hooks via `/backend/*`).
   - After a controller or DTO change: `pnpm api:generate`; commit
     `libs/api-client/openapi.json` and `src/generated`. Every endpoint has
     `@ApiOkResponse`/`@ApiCreatedResponse` with a DTO. New endpoint: the
     checklist at the end of `docs/frontend-backend.md`.
   - Schema change: `libs/data/zenstack/schema.zmodel`, then
     `pnpm db:generate` and `pnpm db:migrate --name <change>`; commit both.
   - UI from `@next-deal/ui` and its tokens; no raw colours, arbitrary values
     or `style` props. A missing value becomes a token or variant in
     `libs/ui`. Every UI string in `apps/web/messages/en.json`.
   - Forms: react-hook-form + Zod, `TextField`/`FormAlert`/`SubmitButton`,
     toast on success; server-action forms use `validateOnSubmit` and
     `noValidate`.
   - New API env var: `apps/api/src/config/env.ts` and `.env.example`. New
     `NEXT_PUBLIC_*`: the web `build` target's env inputs.
3. **Write it minimal from the start (bar 2):**
   - Touch only files in the file budget. Adding a file means first writing in
     `plan.md` which AC needs it.
   - Change the fewest lines that fix the cause. Don't rename, reorder,
     reformat or "modernise" code you didn't have to change.
   - No new abstraction (hook, helper, component) unless it is used in ≥ 2
     places **in this diff** or an AC needs it. Search for an existing one
     first (`rg`, `libs/ui`, `apps/web/src/components`, `apps/web/src/lib`).
   - No props, options or params that nothing in this diff passes.
   - One focused test per AC or edge case, named `'<AC id> <behaviour>'`.
     No whole-tree snapshots.
4. **Two-strikes rule:** if the same problem survives two fix attempts, step
   back, re-read `research.md`, and update `plan.md` and `brief.md` if the
   approach changes. After a third failure, stop and deliver a draft PR that
   says exactly what fails.
5. If reality differs from the plan (an extra caller, an AC that can't be
   met, a spec that is wrong), adapt, record it in `plan.md` under "Changes
   during implementation", update `brief.md`, and revisit the docs decision.
6. **Specs and docs** once the code is green, following
   `${CLAUDE_SKILL_DIR}/references/docs-decision.md`: tick `T<n>` in
   `tasks.md` (and § Verify rows now proven), spec changes with a change-log row, `specs/system/*` and
   other `D<n>` docs. When UI behaviour changes, add or update cases in the
   feature's `test-cases.yml` with `/next-deal-test-cases` (next free id,
   never reuse one). Then `pnpm exec prettier --write <changed files>`.

## Step 5. Verify (all must pass for a ready PR)

Run through Nx and keep the summarised output for the PR:
```bash
cd apps/web && pnpm exec vitest run specs/<file>.spec.tsx   # quick red/green loop only
pnpm nx run-many -t lint typecheck test -p <touched projects>
pnpm nx affected -t lint typecheck test --base=origin/main
pnpm nx run-many -t int-test          # when apps/api or libs/data changed (needs Postgres)
pnpm exec prettier --check <changed files>
pnpm api:generate && git diff --exit-code -- libs/api-client    # API changed
pnpm db:generate && git diff --exit-code -- libs/data/src/generated   # schema changed
node tools/browserstack/src/cli.ts sync-cases --dry-run         # test-cases.yml changed
```
Run noisy suites through a subagent that reports only failures and causes.
Under parallel load a test can time out (for example `lint-rules.spec.ts`);
re-run it alone before calling it a failure. Fix failures in the main session.
For a bug, confirm the Step 4 test went red → green. Check
`git diff origin/main...HEAD -- '*.spec.ts' '*.spec.tsx'`: no existing
assertion weakened or deleted to get green. Check
`grep -rn "<AC id>" apps libs` finds a test for every row in `acs.md`.

**Then commit locally (don't push yet)** as in Step 7.1, so `/code-review`
and `/security-review` see the whole branch. Audit fixes go into new commits
or `git commit --amend` (safe: nothing is pushed yet).

## Step 6. Audit (in this order; each step works on the result of the one before)

1. **AC gate (bar 1).** Re-read `acs.md` against the diff. Every row needs a
   real `file:line` and a passing test named after the AC (or a
   `test-cases.yml` case for a `(manual)` AC). If a row is still ❌/⏳, go back
   to Step 4. Don't start the reviews with a known gap.
2. **Minimal-diff pass (bar 2).** Record `git diff --stat origin/main...HEAD`.
   Walk every hunk and tag it with the AC, root cause, test or `D<n>` it
   serves. Revert every hunk you can't tag: format-only changes, renames,
   unneeded import reorders, unused code, debug logs, leftover comments,
   files outside the budget. Ask of each new function or component: "could an
   existing one do this?" and "is it used ≥ 2 times or needed by an AC?"
   Inline it if not. Write the before → after diff stat to `review.md`.
3. **`/simplify`** (Skill tool), **scoped to this diff.** Accept a cleanup
   only if it keeps behaviour, touches only lines this branch already changed,
   and keeps the diff the same size or smaller. Reject refactors of untouched
   code (list valuable ones as follow-ups in the PR).
4. **`/code-review high`** (Skill tool). Never `max` or `ultra`.
5. **`/security-review`** (Skill tool), then go through
   `${CLAUDE_SKILL_DIR}/../next-deal-pr-review/references/security-checklist.md`
   for the sections the diff touches (org scoping and row policies, auth,
   input validation, secrets and personal data in logs). A finding is real
   only with a source → sink → impact chain. Fix every real one, even a small
   one.
6. **Independent fresh-context reviewer.** Spawn a general-purpose subagent
   that has not seen your reasoning. Give it only the AC text from `spec.md`,
   `acs.md` with the Code/Test columns **blanked**, `brief.md`, the diff
   (`git diff origin/main...HEAD`), and the security checklist path. Ask for a
   read-only review in the style of `/next-deal-pr-review`, returning:
   - its **own** AC matrix (AC → `file:line` → met/partial/not met → test);
   - **hunks no AC needs** (scope creep, over-engineering, duplicated helpers
     with the existing helper's `file:line`);
   - **security issues** with a source → sink → impact chain;
   - regressions in other callers, roles or orgs, and CLAUDE.md or
     constitution violations;
   - **docs:** any claim in changed specs/docs that the code contradicts, and
     any spec or doc (`specs/system/*`, glossary, `docs/*.md`, README) the
     diff makes wrong but doesn't update.
   It skips style nits and gives `file:line` and severity for every finding.
   Any difference between its AC matrix and yours is a finding.
7. Triage every finding in `review.md` as **fix** / **won't fix (reason)** /
   **not a bug (evidence)**. Reviewers always find *something*; fix the real
   ones **minimally**, then re-run Step 5 and the minimal-diff pass.
8. Repeat 4–7 at most once more if the first round produced fixes. Anything
   still open and important → draft PR with the item listed. Always a draft:
   an AC not fully met, or an open exploitable security finding.
9. **Docs final check.** Re-read every `D<n>` change against the final code
   (behaviour, paths, endpoint shapes, messages).

## Step 7. Commit, push, open the PR, watch CI

1. (First done at the end of Step 5; here make sure audit fixes are
   committed.) Stage only this task's files: never `.env*`, scratch notes or
   `.vscode/extensions.json`. Hooks run on commit; **never `--no-verify`**.
   Subject (CI job `commit-tags` rejects commits without the tag):
   ```
   [P<n>] F02 T3: <imperative summary>      (a task)
   [P<n>] F01: Fix <summary>                (a bug or issue)
   ```
   One commit is fine. Spec-only changes may go in their own commit
   (`[P<n>] F01: Update spec for ...`), but the `tasks.md` tick goes in the
   commit with the code. End every commit message with the
   `Co-Authored-By: Claude ...` trailer from the harness attribution reminder.
2. `git fetch origin`. If the branch moved on `origin`, `git pull --no-rebase`;
   if its PR base (`main` or the previous phase branch) moved and conflicts,
   merge it in (`[P<n>] Merge <base> into <branch>`), re-run Step 5, then
   `git push -u origin <branch>`. **Never rebase or force-push** a pushed
   branch. On `main` (work outside a phase): push to `main` and skip the PR
   steps below; report the commit instead.
3. Write `pr.md` in plain English:
   - **⚠️ Needs attention** (draft only, at the very top): what and why.
   - **Why:** the three `brief.md` paragraphs. Link the task, run file case
     or issue (`Closes #<n>` for an issue).
   - **What changed:** grouped by concern, one line per file with a relative
     link (`[apps/web/src/...](apps/web/src/...)`).
   - **Acceptance criteria:** the `acs.md` table (AC · code · test · ✅/❌); it
     must read n/n ✅ for a ready PR.
   - **Tests:** the commands from Step 5 and their results, and what was not
     checked (for example manual cases still to run).
   - **Decisions and assumptions** made without Vu, including spec changes.
   - **Review:** diff size (`<n> files, +a/−b`), hunks removed by the
     minimal-diff pass, findings fixed and won't-fix with reasons, and
     **Security:** `/security-review` + checklist → "no findings" or each
     finding and its fix.
   - **Docs:** each `D<n>` with its path and a one-line reason, or
     "none: <reason>".
   - **Follow-ups** (optional): refactors left out to keep the diff minimal.
   - End with the PR attribution line from the harness reminder
     (`🤖 Generated with [Claude Code](https://claude.com/claude-code)`).
   No emails, tokens, account ids or `.env` values anywhere in the body.
4. The phase has one PR. If `gh pr list --head <branch>` shows it, the push
   updates it: add this work as a section of its body (`gh pr view --json body`,
   then `gh pr edit --body-file`), keeping the other sections. Otherwise
   create it, based on `main` or, when the phase branch is stacked, on the
   previous phase branch:
   ```bash
   gh pr create --base <main | previous phase branch> --head <branch> \
     --title "[P<n>] Phase <n>: <phase theme>" --body-file <scratch>/pr.md [--draft]
   ```
   Use `--draft` if: the root cause is only probable, a gate failed, an AC is
   not fully met, an exploitable security finding is open, an important review
   item is open, the change needs a decision Vu hasn't made (Step 3.1), or a
   spec change alters behaviour Vu already settled. An existing phase PR is
   not turned back to draft for one task: put the reason at the top of its
   body under **⚠️ Needs attention** and in the report.
5. `gh pr checks <n> --watch`. If `commit-tags` or `check` fails, read the log
   (`gh run view <run-id> --log-failed`), fix in a new commit, push, and watch
   again, at most twice. Still red → `gh pr ready <n> --undo` (draft) and list
   it under Needs attention.
6. Mark `status.md` done. Leave the checkout on the branch so Vu can review
   it there; `/next-deal-cleanup` deletes the phase branch after the merge.

## Final report (in Vietnamese, technical terms in English)

```markdown
## <work id>: <PR link>  (Ready | Draft: <one-line reason>)
Branch: `<branch>` (checked out in `next-deal`)

<the three brief.md paragraphs, in Vietnamese>

**ACs:** <n>/<n> đạt, mỗi AC có code + test
**Thay đổi:** <n files, +a/−b>, one line each for the main ones
**Tests:** <added>, all green · lint ✓ · typecheck ✓ · CI ✓
**Audit:** minimal-diff bỏ <k> hunks · <x> findings đã sửa, <y> won't-fix · security: <không có | n đã sửa>
**Docs/spec:** <paths> | không cần (<lý do>)

**Giả định:** <bullets, only if any>
**Anh kiểm tra giúp:** <1–3 numbered manual checks, no jargon>
```
Then say that `/steward` can watch the PR (CI and review comments) and
`/next-deal-address-pr-feedback` can handle review threads.

## Anti-patterns

- Asking Vu questions mid-run (except the draft-spec rule).
- Shipping a doubtful change as a ready PR instead of a draft.
- A git worktree, a branch per task, or committing Vu's own files.
- Starting with uncommitted changes in the checkout that aren't Vu's
  `.vscode/extensions.json`.
- Subagents editing code, or code split from its tests.
- Behaviour that changed while the spec stayed the same, or a task left
  unticked.
- Calling an AC "met" without a `file:line` and a test named after it.
- Drive-by refactors, new helpers or props only one place uses, or `/simplify`
  and review fixes spreading into code this branch didn't need to change.
- Skipping `/security-review` because the change "looks UI-only".
- Leaving a `specs/system/*` file, glossary or doc wrong after the change.
- Weakening or deleting tests to get green.
- `--no-verify`, force-pushing, pushing to `main`, or merging the PR.
- Secrets, emails, `.env` values or account ids in commits, PRs or logs.
