---
name: next-deal-browser-test
description: Run next-deal's manual test cases in a real browser with agent-browser, against main or a branch on the local stack, and write a run file with measured evidence (qa/<fNN>/run-<date>.md). Also does a before/after check of a PR (main vs the branch, same data). Signs in with the QA fixture accounts from the agent-browser vault (Vu never signs in by hand), works in Vu's main checkout (no worktrees), uses web :3000/API :3001 or :3100/:3101 when those are busy, stubs Cognito calls that would change real accounts, measures instead of eyeballing, and offers a fix PR for failures. Use when asked to "test F01 in the browser", "run F01-TC10..TC20", "run the manual test cases on phase-2/f01-form-errors", "before/after for PR 12", or "/next-deal-browser-test F01".
argument-hint: "<F01 | F01-TC10..TC20 | F01-TC34> [on <branch> | #<PR>]  or  #<PR> for before/after"
---

# Browser-test next-deal (agent-browser)

Proves behaviour in the **real app** (local stack, real browser, real
Cognito sign-in with the QA fixture accounts) and leaves measured evidence. Two modes:

- **Run cases:** `F01` (all), `F01-TC10..TC20` or `F01-TC34`, against `main`
  (default) or `on <branch>` / `#<PR>`. Output:
  `~/git/next-deal-workspace/qa/<fNN>/run-<YYYY-MM-DD>.md`.
- **Before/after a PR:** `#<PR>`. The same views and data on `main` and on
  the branch. Output: `qa/<fNN>/pr-<n>-<date>.md` plus screenshots.

`/next-deal-test-cases` writes the cases; this skill runs them. Vu wants
careful verification: real measurements, not "looks fine". Report to him in
Vietnamese (technical terms in English); the run file is in English.

## 0. Preconditions

1. **Build under test (Vu's rules, 2026-12-21).** Use Vu's main checkout,
   `~/git/next-deal-workspace/next-deal`, switched to the branch under test
   (a phase branch, or `main`): `git fetch origin && git switch <branch> &&
   git pull --ff-only`. No git worktree. The tree must be clean apart from his
   `.vscode/extensions.json` (`git status --porcelain`); if not, stop and ask.
   Leave the checkout on the branch under test when done.
2. **Setup:** `pnpm install --frozen-lockfile` (background) if the lockfile
   changed. Never print `.env`; check keys exist with
   `grep -c '^NEXT_PUBLIC_COGNITO_' .env`. Test data goes in a database of
   its own (`nextdeal_qa_<fNN>`, created with `createdb`), so Vu's dev data
   stays as it is: set `DATABASE_URL` to it for `db:deploy`, the seeds and
   the API, never echoing the URL.
3. **agent-browser:** `which agent-browser || npm install -g agent-browser`,
   then `agent-browser install` once. `agent-browser skills get core` if
   unsure about a command.
4. **Cases:** read `specs/features/<NN>-*/test-cases.yml` **from the build
   under test** (a branch may add cases) and the ACs they cover in `spec.md`.
   If the cases you need don't exist, run `/next-deal-test-cases` first.

## 1. Start the local stack (web :3000 and API :3001, else :3100 and :3101)

```bash
export AB_SCRIPTS=${CLAUDE_SKILL_DIR}/scripts LOGS=${TMPDIR:-/tmp}/next-deal-qa
source "$AB_SCRIPTS/ab-helpers.sh"; mkdir -p "$LOGS"
port_owner 3000; port_owner 3001      # must print nothing
WEB=3000 API=3001                     # or 3100 / 3101, below
```
- If 3000 or 3001 is busy (Vu's own `pnpm dev`, another project's dev
  server), never stop it: use `WEB=3100 API=3101` and check those are free.
  Only if they are busy too, tell Vu the PIDs and commands and wait.
- **Postgres:** `pnpm deps:up` (Docker). Without Docker, a local `pg_ctl`
  cluster: `pg_ctl -D <dir> status`, start it if stopped (ask Vu for the data
  dir if you can't find it). Remember what you started.
- `pnpm db:deploy`, then `pnpm db:seed` and `pnpm db:seed:qa` (the QA
  fixture organisations, users and disputes; localhost only, idempotent).
- **Build and start** (production build, as users get it):
  `pnpm nx run-many -t build -p api web` (and `worker` when the cases need
  queued jobs), then with `run_in_background`:
  `API_PORT=$API pnpm nx run api:serve:production > $LOGS/api.log 2>&1` and
  `cd apps/web && API_URL=http://localhost:$API pnpm exec next start -p $WEB > $LOGS/web.log 2>&1`.
  For one quick case `pnpm dev` is fine (3000/3001 only); say which in the
  run file.
- `wait_for_server http://localhost:$API/health $LOGS/api.log` and
  `wait_for_server http://localhost:$WEB/login $LOGS/web.log`.
- Sign-in uses the real Cognito dev user pool from `.env`. Never test
  against a deployed environment.

## 2. Browser and sign-in

Sign in with the **QA fixture accounts** (`libs/data/zenstack/qa-fixtures.json`):
`owner-a`, `member-a`, `viewer-a` (QA Org A), `owner-b` (QA Org B),
`owner-c` (QA Org C) and `invitee` (no organisation), emails
`qa-<key>@example.invalid`, real users in the dev Cognito pool. Their
passwords live only in this machine's agent-browser vault as `nd-qa-<key>`.

```bash
export AB_SESSION=nd-f01-owner-a      # one session per account
ab --headed open http://localhost:$WEB/login
agent-browser --session $AB_SESSION auth login nd-qa-owner-a --url http://localhost:$WEB/login
ab set viewport 1280 900
```
- Pick the account the case's preconditions name (role, organisation). Use
  one session per account to play two organisations at once.
- Vu does **not** sign in by hand, and you never ask for, type, print or
  store a password. `agent-browser auth list` shows the vault entries. If one
  is missing, stop and tell Vu: the accounts and vault are recreated with
  `infra/scripts/create-qa-users.sh`, which needs his AWS admin MFA code.
- After `pnpm db:seed:qa` reruns, open sessions keep a stale `active-org`
  cookie: go to `/organisations` again.
- Signed-out cases: a session that never signed in
  (`AB_SESSION=nd-f01-anon ab open …`). Run cases that sign out last.

## 3. Cognito: stub what changes accounts

- **Real pool** for: the QA accounts' sign-in, token refresh, sign-out, and wrong-password
  checks with a non-existent `@example.invalid` email.
- **Stubbed** (would change a real account): sign up, confirm, resend code,
  forgot/reset password, change password, attribute updates.
  `scripts/cognito-stub.js` patches `window.fetch` in the page and answers by
  the `x-amz-target` header; `cognito_stub` installs it with a map
  target → response:
  ```bash
  cognito_stub '{"SignUp":{"body":{"UserConfirmed":false,"UserSub":"stub-sub"},"delay":1500},
                 "ConfirmSignUp":{"error":"CodeMismatchException","message":"Invalid code"}}'
  ```
  `delay` keeps the request pending so you can check the loading state.
  Account-changing targets missing from the map are blocked (`StubMissing`),
  never sent; add a stub and redo the case.
- **Order:** full page load → `cognito_stub` → `ab network requests --clear`
  → act → `cognito_log` and `ab network requests --filter cognito-idp`. A full
  load (open, reload) removes the stub: install it again. Every
  `cognito-idp` request in the network list must match a `passed (real)`
  entry in the log; anything else is a **leak**: record what was sent, for
  which test email and what changed, in the run file and the report.

## 4. Run the cases

For each case, in file order (preconditions may need an earlier case):
1. **Data:** local DB only. Create it through the UI; seed what the UI can't
   (e.g. cross-org disputes) with SQL: `set -a; . ./.env; set +a;
   psql "$DATABASE_URL" -c '…'` (never echo the URL). Name it "QA run: …"
   and note everything you create.
2. **Act like a user:** `ab snapshot -i`, then `ab click @eN`,
   `ab fill @eN "…"`, `ab press Tab|Enter|Escape` for keyboard cases.
   Re-snapshot after each navigation (refs go stale). Radix menus, selects,
   navigation menus, tooltips, dialogs and sheets need real pointer events:
   `click @eN` / `hover @eN`, never `element.click()` in `eval` (it may open
   nothing and look like a bug).
3. **Measure, don't eyeball:**
   - `alerts`: alerts, field errors with their `aria-describedby` link,
     toasts, fields the browser itself would block (a form without
     `noValidate`) and the focused element.
   - `measure '{"name":"css selector",…}'` (`scripts/measure.js`): boxes,
     real gaps between neighbours, padding, radius, colours in hex, fonts,
     and `_page.sidewaysScroll`. Layout cases: 360, 768 and 1280 wide
     (`ab set viewport 360 800`).
   - `ab get url`, `ab network requests --filter /backend` for API calls.
4. **Compare exactly** with the case's expected text and the AC. UI strings
   come from `apps/web/messages/en.json`. If the UI matches the spec but the
   case text doesn't, it's a case-text fix, not a bug.
5. **Screenshot** views that prove a layout or a failure:
   `ab screenshot ~/git/next-deal-workspace/qa/<fNN>/run-<date>/<TC>.png`.
   Look at the image.
6. **Result:** ✅ pass with the measured values · ⚠️ partial (what wasn't
   checked and why) · ❌ fail (seen vs expected, AC id, `file:line` of the
   cause if you can find it by reading) · ⏭ not run (reason; name the unit
   test that covers the AC if there is one: `rg "AUTH-R10.2" apps`). Add
   "(stubbed)" when the stub answered.

Don't fix code during a run. Don't commit or push.

## 5. The run file

`~/git/next-deal-workspace/qa/<fNN>/run-<YYYY-MM-DD>.md` (add `-2` if
today's exists). Not in the repo, never committed.

```markdown
# F01 test run, <date>

- Build: `<main | branch>` at `<short sha>`, <production build | pnpm dev> on http://localhost:<WEB>, API on :<API>, local Postgres (`<database>`), real Cognito dev pool.
- Browser: agent-browser (Chrome), 1280×900 unless a width is given.
- Accounts: QA fixtures `<keys>` (vault sign-in; no password seen by the tester).
- Stubbed: <which Cognito calls were answered in the page; leaks, if any>.

Result: **<n> pass, <n> partial, <n> fail, <n> not run** (<n> cases).

| Case | Result | Evidence |
|---|---|---|
| TC01 <title> | ✅ (stubbed) | <measured values, URLs, exact texts> |

## Found

1. **TC34 (bug, AUTH-R19.5):** <what happens, what the AC says, `path/file.tsx:42`, likely fix>.
2. **Test case text:** <cases whose wording no longer matches the UI>.

## Data left behind (local only)

- <organisations, records, settings changed; "none">
```

## 6. Before/after a PR

1. `gh pr view <n> --json number,title,headRefName,body,files` and
   `gh pr diff <n>`. Views to check: cases the PR adds or changes in
   `test-cases.yml`, cases whose `covers` match ACs the PR touches, and one
   unchanged neighbour view as a regression check. No cases yet: run
   `/next-deal-test-cases #<n>` first.
2. **Same data, ports and accounts on both sides.** Create the data first.
   In the main checkout: `git switch --detach <PR base>` (`main` or the
   previous phase branch), section 1, capture each view
   (`before-<view>.png` plus `measure` output), stop the servers; then
   `git switch <PR branch>`, `pnpm db:deploy` if the PR adds a migration (so
   the base runs first), and capture the same views (`after-<view>.png`).
   Don't submit data on one side only. End on the PR branch.
3. Write `qa/<fNN>/pr-<n>-<date>.md`: the run header, then
   `| View | Before | After | Note |` with image paths and measured values
   ("gap 8 → 16 px"), then the cases table as in section 5. Evidence stays
   local; put it in the PR only if Vu asks.

## 7. Clean up

- `ab close` in every session you opened.
- Stop only what you started: `port_owner $WEB`; if it is the server you
  started, `stop_port $WEB`; same for `$API`. Postgres:
  `pnpm deps:down` or `pg_ctl -D <dir> stop` only if you started it. The
  background task then exits non-zero; that's expected.
- Leave the checkout on the branch under test, and the test database and
  data (they're listed in the run file).

## 8. Report (Vietnamese, short)

- Build and commit, counts, and a table `Case | Kết quả | Bằng chứng` with the
  key numbers; bugs found (AC id, `file:line`); Cognito leaks; data left
  behind; the run file path.
- For each ❌, offer a fix PR, don't fix unasked: "Em mở PR sửa F01-TC34 nhé?
  (`/next-deal-do-task F01-TC34`)". Case-text fixes go through
  `/next-deal-test-cases`.

## Don't

- Test against a deployed environment, or kill a process you didn't start.
- Create a git worktree or a branch for a run.
- Ask Vu to sign in, ask for, type, print or save any password; print `.env`; put real emails, tokens
  or ids in files or chat (log user ids, not emails).
- Let an account-changing Cognito call reach the real pool.
- Use `element.click()` on Radix components.
- Mark ✅ without a measurement, an exact text or a screenshot you looked at.
- Change code, commit, push or post to a PR during a run unless Vu asks.
