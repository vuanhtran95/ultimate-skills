---
name: next-deal-investigate
description: Deep investigation before any code is written in next-deal. Takes a bug (a failed manual test case like F01-TC34 from a qa run file, a GitHub issue number, an error, log or stack trace, or a description) or a feature task to map (F02 T3, or F02 for its first unticked task). Switches the main checkout to the phase branch (no worktree, no new branch), traces the real flow across web, api-client, API, ZenStack and Postgres (and Cognito/Amplify for auth), proves the root cause with file:line evidence (ideally a failing test named after the AC), or maps the task to ACs, files, patterns and tests. Writes research.md under qa/work. Use when asked to "investigate F01-TC34", "dig into issue 42", "why does X happen", "find the root cause", "map F02 T3 before coding", or "/next-deal-investigate F01-TC34". Called by /next-deal-do-task with `autonomous`.
argument-hint: "<F01-TC34 | F02 T3 | F02 | issue number | error or description> [autonomous]"
---

# Investigate a bug or map a task

The goal is a **proven root cause**, not a plausible story. A cause is proven
when you can point to the exact lines, explain the mechanism step by step from
the user's action to the symptom, and (ideally) reproduce it with a failing
test. For a feature task the goal is a **map**: ACs, files, the pattern to
copy, the tests that prove it. Don't write the fix; finish with options.

**Read-only on code.** The only code you may write is a failing test that
reproduces the bug, left uncommitted and listed in research.md. Work in Vu's
main checkout (`~/git/next-deal-workspace/next-deal`) on the phase branch
(Step 1): no git worktrees, no new branch per bug or task (Vu's rules,
2026-12-21). Never stash, reset or discard changes there. It often has a
modified `.vscode/extensions.json`; leave it alone.

**Talking to Vu:** questions and the chat summary in Vietnamese, technical
terms in English. research.md is in plain English. Never print `.env` values;
no secrets, tokens or emails in commands, files or chat (log user ids).

**Autonomous mode.** If `$ARGUMENTS` contains `autonomous` (as when
`/next-deal-do-task` calls this skill), never ask anything:
- Where a step says "ask Vu", make the safest reasonable assumption and list
  it under "Assumptions".
- Evidence only Vu could give (his browser, his Cognito account) becomes an
  open question; continue with the best-supported hypothesis.
- A `draft` spec is not a stop here: list its open questions in research.md.
  `/next-deal-do-task` decides.
- Never discard uncommitted work in the checkout: if it belongs to this id
  (an earlier run's failing test), reuse it and note it; otherwise stop and
  say which files.
- Finish with research.md and the summary; don't offer to implement.

## Step 0. Gather the inputs

Parse `$ARGUMENTS` and the message:

| Input | Where to read it | Work id |
|---|---|---|
| `F01-TC34` | The newest `~/git/next-deal-workspace/qa/f01/run-*.md` that mentions it (`grep -l TC34`): its row, evidence and any "Issues found" note. Then the case in `specs/features/01-*/test-cases.yml` (`id: F01-TC34`): steps, expected, `covers` | `f01-tc34` |
| GitHub issue `42` / `#42` | `gh issue view 42 --comments` (run inside the repo). Newer comments override the body | `issue-42` |
| `F02 T3` / `F02` | `specs/features/02-*/tasks.md` (`F02` alone = the first unticked task), then spec.md, design.md and the `specs/system/*` files design.md links | `f02-t3` |
| Error, log, stack trace or description | The text itself; find the feature from the route, message or file names | `<feature>-<word>` or a short slug |

Then read the ACs it touches in the feature's `spec.md` (EARS ids like
`AUTH-R19.5`) and the frontmatter `status`. Also read
`specs/constitution.md` once per session and the relevant `specs/system/*`
(`api-contract.md` for error shapes, `auth-and-tenancy.md`, `ui.md` for forms
and layout, `domain-model.md`, `quality.md`).

## Step 1. Branch

Name the work `<work> = <id>-<2-4 words>`, lowercase kebab-case, e.g.
`f01-tc34-raise-form-errors`. Use it everywhere:
- notes `~/git/next-deal-workspace/qa/work/<work>/research.md` (outside the
  repos, never committed).

The branch is the phase's own: `phase-<n>/<phase-slug>` for the phase the
work belongs to, if its PR is open (find it with
`git branch -r --list 'origin/phase-<n>/*'`); otherwise `main` (the work fixes
a phase already merged). Never create a branch here: if the phase has no
branch yet, investigate on `main` and say so; `/next-deal-do-task` creates it.

```bash
M=~/git/next-deal-workspace/next-deal
git -C $M fetch origin
git -C $M status --porcelain        # only .vscode/extensions.json may show
git -C $M switch <branch> && git -C $M pull --ff-only
ls ~/git/next-deal-workspace/qa/work | grep -i <id>
```
- Notes for this id exist: **reuse them** (their name wins over yours).
- Other uncommitted changes in the checkout: stop and ask (autonomous: stop
  with a blocker naming the files); never stash or discard them.
- Tell Vu in one line: branch and base commit.

Run everything with `git -C $M` or `cd $M && …`. Only to run tests:
`pnpm install --frozen-lockfile --prefer-offline` (background). Don't push,
commit or open a PR here.

## Step 2. Pin down the problem

Write one short block:
- **Sources:** run file and case, issue, spec ACs, pasted evidence.
- **Expected vs actual**, precisely. Expected comes from the AC and the test
  case, not from what the code does.
- **Reproduce:** steps, page, org and role, signed in or not, width for layout
  bugs, local build or `pnpm dev`.
- **Type:** bug, spec gap (the spec is silent or wrong), test-case error (the
  case text is wrong, e.g. a renamed label), data problem, or contract problem
  with next-deal-ai.

In standalone mode, if expected behaviour or the repro is unknown and it
changes where you would look, ask Vu now (one short list). Otherwise state
assumptions and go on.

## Step 3. Map the feature to code

Start from what the user sees and walk inwards:
1. **Text:** search the visible string in `apps/web/messages/en.json`, then
   its key in `apps/web/src`.
2. **Web:** route in `apps/web/src/app/` (`(auth)`, `app/(dashboard)`,
   `(standalone)`), page or layout, client component, form (Zod schema,
   `src/components/form/*`), server action (`*-actions.ts`), redirects and
   route rules (`src/proxy.ts`, `src/lib/route-rules.ts`).
3. **Client to API:** server code calls `@/lib/api/server` (adds auth and
   active-org headers, `src/lib/api/headers.ts`); client hooks go through
   `src/app/backend/[...path]`. The generated client is
   `libs/api-client/src/generated` from `libs/api-client/openapi.json`; check
   it matches the controller (stale generation is a real cause).
4. **API:** `apps/api/src/<module>/` controller, DTO (class-validator
   messages like "title should not be empty" come from here), service; guards
   in `apps/api/src/auth/` (`auth.guard.ts`, `active-org.guard.ts`,
   `token-verifier.ts`, `user-directory.ts` for provisioning); config in
   `apps/api/src/config/env.ts`.
5. **Data:** `libs/data/zenstack/schema.zmodel` (models, `@@allow`/`@@deny`
   policies if any, otherwise the service's own org filter),
   `libs/data/src/lib/{client,errors}.ts`, migrations. Read-only `SELECT`s on
   the local DB are fine; take the connection from `.env` without echoing it.
6. **Auth:** Amplify v6 in `apps/web/src/lib/amplify/` and
   `src/lib/auth/{auth-errors,schemas}.ts`; Cognito resources in `libs/infra`
   (AuthStack). Never call Cognito in a way that changes a real account.
7. **AI:** model and document work lives in next-deal-ai, behind
   `next-deal-ai/specs/contract.md`.

## Step 4. Trace the real flow

Read code fully, not grep fragments. Follow the failing scenario end to end
with its concrete values (this role, this org, empty vs spaces vs valid):
form state → Zod → server action or hook → `/backend/*` or server client →
headers → guard → DTO validation → service → ZenStack query → response →
error mapping → message key → render.

At each hop ask: what arrives, what leaves, could it be wrong here (null,
untrimmed, wrong org, missing header, raw API text shown instead of a
catalogue string, cached Nx build with an old `NEXT_PUBLIC_*`)? Check browser
behaviour too: `required` without `noValidate` shows the browser bubble
instead of the inline error.

## Step 5. Use history

- `git -C $M log --oneline -20 -- <files>`, `git log -S "<symbol>"`,
  `git log --grep "<word>" -i` for similar past fixes.
- Find the PR that introduced the suspect change (`gh pr list --state merged
  --search <sha>`, `gh pr view <n> --json title,body,files`) and the spec
  version at that time: the "bug" may be intended, or the spec may have moved.
- Regression with a known-good point: `git -C $M bisect` in the checkout,
  only while its tree is clean (commit nothing for it), and always
  `git bisect reset` back to the branch when done. No worktree.

## Step 6. Hypotheses, then proof

Write 1–4 candidate causes, each with the evidence that would confirm or kill
it. Get that evidence, preferring in order:
1. **A failing test** named after the AC (`it('AUTH-R19.5 shows the title
   error inline', …)`): web in `apps/web/specs/` (`cd $M/apps/web && pnpm
   exec vitest run specs/x.spec.tsx`), API unit next to the code (`pnpm nx
   test api`), API integration `*.int.spec.ts` (`pnpm nx int-test api`, needs
   Postgres from `pnpm deps:up`). Leave it uncommitted; list it in research.md.
2. **The code path walked** with the case's values, showing the exact branch
   taken.
3. **The local app**, following `${CLAUDE_SKILL_DIR}/../next-deal-browser-test/`
   (local servers, Cognito stubs, no password typed).
4. **Ask Vu** for what only he can check, with a precise instruction
   (autonomous: an open question).

Kill hypotheses explicitly. The proven cause must explain **every** symptom
in the case or issue; if it explains only some, keep going. If the cause is
in the API or data while the symptom is in the web (or the reverse), say so
with the payload, endpoint and field.

## Step 7. Blast radius

- Every other caller of the faulty code (`rg -n`) and whether it has the same
  bug or would change with the fix.
- The same pattern elsewhere (other forms, other DTOs, other guards).
- Other ACs and test cases (`covers:`) the fix touches, and whether the spec
  or `test-cases.yml` needs to change with it.

## Feature task: map instead of root cause

For `F02 T3`, do Steps 0–5 with the task in place of the bug, then map:
the ACs the task serves (`_Serves:_`) and its `_Done when:_`; the current
code each AC touches (file:line); the closest existing pattern to copy; the
files to add or change; generated steps (`pnpm api:generate`,
`pnpm db:generate` + `pnpm db:migrate --name x`, `env.ts` + `.env.example`);
tests to add, named by AC; spec, `specs/system/*` and `test-cases.yml`
updates; risks (org isolation, auth, migrations); open questions. If the
status is `draft`, list its open questions first.

## Step 8. Write research.md

Save to `~/git/next-deal-workspace/qa/work/<work>/research.md` (append a dated
section if it exists):

```markdown
# <work>: <title>

Branch: `<phase branch | main>` · Base: <sha>
Status: Root cause proven | Probable (needs <X>) | Not found | Task mapped

## In plain words
**The problem:** <1–3 sentences, product terms, no code names>
**Why it happens:** <1–3 sentences; at most one code term, explained>
**The fix:** <1–3 sentences: what changes and what the user sees after>

## Problem
Sources: … / Expected (AC ids): … / Actual: … / Repro: … / Conditions: …

## Root cause (or Task map)
`path/file.ts:123`: <what it does wrong>
Mechanism: <step-by-step chain with values>
Introduced by: <commit / PR #n> · Regression: yes/no
Evidence: <failing test path and output / path walk / data>

## Hypotheses ruled out
- <hypothesis>: <evidence that killed it>

## Blast radius
## Fix options
1. **<Recommended>**: change, files, spec/test-case updates, risk
2. <alternative>

## Test plan
- Tests to add (file, `it('<AC id> …')`), Nx commands to run
- Manual cases to re-run (`F01-TC34` …), widths, roles

## Assumptions
## Open questions
```

Keep "In plain words" under ~120 words, readable alone; say "probable" there
if it is. Then give Vu a short summary in Vietnamese: status, root cause in one line
with file:line, recommended fix, path to research.md. In standalone mode,
offer to implement next on the same branch (with `/next-deal-do-task`); don't
start without his OK.
